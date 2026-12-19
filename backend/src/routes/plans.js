const express = require('express');
const { z } = require('zod');
const { HttpError, asyncHandler, weekStartOf, todayISO, addDays, isISODate } = require('../utils/helpers');
const { withTx } = require('../db/pool');
const { loadExercises, buildContext, insertPlan, loadPlan, latestPlanId, loadLogs } = require('../services/store');
const { generatePlan, findSubstitutes, GENERATOR_VERSION } = require('../services/planGenerator');
const { evaluateExercise } = require('../services/eligibility');
const { computeAdaptation, MODES } = require('../services/adaptation');

/** Defence in depth: a generated plan may NEVER contain an exercise the athlete is not eligible for. */
function assertPlanSafe(sessions, exercises, ctx) {
  const byId = new Map(exercises.map((e) => [e.id, e]));
  for (const s of sessions) {
    for (const pe of s.exercises) {
      const ex = byId.get(pe.exercise_id);
      if (!ex || !evaluateExercise(ex, ctx).eligible) {
        throw new Error(`Safety check failed: exercise ${pe.exercise_id} is not eligible`);
      }
    }
  }
}

async function requireReadyProfile(pool, userId) {
  const bundle = await buildContext(pool, userId);
  if (!bundle.profile || !bundle.ability) {
    throw new HttpError(409, 'Finish your profile (goals and ability profile) before creating a plan.', 'profile_incomplete');
  }
  return bundle;
}

module.exports = ({ pool, config, auth }) => {
  const r = express.Router();
  r.use(auth);

  r.post('/generate', asyncHandler(async (req, res) => {
    const body = z.object({ week_start: z.string().optional() }).parse(req.body || {});
    if (body.week_start && !isISODate(body.week_start)) throw new HttpError(400, 'week_start must be YYYY-MM-DD', 'validation');
    const weekStart = weekStartOf(body.week_start || todayISO());
    const { profile, ctx } = await requireReadyProfile(pool, req.user.id);
    const exercises = await loadExercises(pool);

    const planId = await withTx(pool, async (c) => {
      const prev = await c.query('SELECT COALESCE(MAX(version),0) AS v FROM plans WHERE user_id=$1 AND week_start=$2', [req.user.id, weekStart]);
      const nextVersion = Number(prev.rows[0].v) + 1;
      const generated = generatePlan(profile, ctx, exercises, { seed: `${req.user.id}:${weekStart}:${nextVersion}` });
      assertPlanSafe(generated.sessions, exercises, ctx);
      return insertPlan(c, req.user.id, weekStart, generated, { goal: profile.goal, source: nextVersion > 1 ? 'regenerated' : 'generated' });
    });
    res.status(201).json({ plan: await loadPlan(pool, planId) });
  }));

  r.get('/current', asyncHandler(async (req, res) => {
    const id = await latestPlanId(pool, req.user.id);
    res.json({ plan: id ? await loadPlan(pool, id) : null, generator_version: GENERATOR_VERSION });
  }));

  r.get('/', asyncHandler(async (req, res) => {
    const { rows } = await pool.query('SELECT id, week_start, version, goal, source, generator_version, created_at FROM plans WHERE user_id = $1 ORDER BY week_start DESC, version DESC LIMIT 60', [req.user.id]);
    res.json({ plans: rows });
  }));

  r.post('/adapt', asyncHandler(async (req, res) => {
    if (!config.flags.plan_adaptation) throw new HttpError(404, 'Not available', 'disabled');
    const { profile, ctx } = await requireReadyProfile(pool, req.user.id);
    const currentId = await latestPlanId(pool, req.user.id);
    if (!currentId) throw new HttpError(409, 'Create a plan first.', 'no_plan');
    const current = await loadPlan(pool, currentId);
    const logs = await loadLogs(pool, req.user.id, { limit: 500 });
    const result = computeAdaptation(current, logs);
    if (result.mode === MODES.NO_DATA) throw new HttpError(409, 'Log at least one workout from this plan before adapting next week.', 'no_data');

    const exercises = await loadExercises(pool);
    const nextWeek = addDays(current.week_start, 7);
    const planId = await withTx(pool, async (c) => {
      const prev = await c.query('SELECT COALESCE(MAX(version),0) AS v FROM plans WHERE user_id=$1 AND week_start=$2', [req.user.id, nextWeek]);
      const nextVersion = Number(prev.rows[0].v) + 1;
      const previousIds = new Set(current.sessions.flatMap((s) => s.exercises.map((e) => e.exercise_id)));
      const generated = generatePlan(profile, ctx, exercises, {
        seed: `${req.user.id}:${nextWeek}:${nextVersion}`,
        previousExerciseIds: previousIds,
        targets: result.perExercise,
      });
      assertPlanSafe(generated.sessions, exercises, ctx);
      return insertPlan(c, req.user.id, nextWeek, generated, {
        goal: profile.goal,
        source: 'adapted',
        adaptation: { mode: result.mode, reasons: result.reasons, stats: result.stats, needs_professional: result.needsProfessional, from_plan_id: current.id },
      });
    });
    res.status(201).json({ plan: await loadPlan(pool, planId) });
  }));

  r.get('/:id', asyncHandler(async (req, res) => {
    const plan = await loadPlan(pool, Number(req.params.id));
    if (!plan || plan.user_id !== req.user.id) throw new HttpError(404, 'Plan not found.', 'not_found');
    res.json({ plan });
  }));

  // ---- Substitution
  async function locate(req) {
    const { rows } = await pool.query(
      `SELECT pe.*, s.id AS sid, p.user_id FROM planned_exercises pe
       JOIN planned_sessions s ON s.id = pe.session_id JOIN plans p ON p.id = s.plan_id
       WHERE pe.id = $1 AND p.id = $2`,
      [Number(req.params.peId), Number(req.params.id)]
    );
    if (!rows[0] || rows[0].user_id !== req.user.id) throw new HttpError(404, 'Exercise not found in this plan.', 'not_found');
    return rows[0];
  }

  r.get('/:id/exercises/:peId/alternatives', asyncHandler(async (req, res) => {
    const pe = await locate(req);
    const [exercises, { ctx }] = await Promise.all([loadExercises(pool), buildContext(pool, req.user.id)]);
    const current = exercises.find((e) => e.id === pe.exercise_id);
    const sib = await pool.query('SELECT exercise_id FROM planned_exercises WHERE session_id = $1', [pe.sid]);
    const options = findSubstitutes(current, exercises, ctx, sib.rows.map((x) => x.exercise_id));
    res.json({ alternatives: options.slice(0, 12) });
  }));

  r.post('/:id/exercises/:peId/substitute', asyncHandler(async (req, res) => {
    const body = z.object({ exercise_id: z.number().int().optional() }).parse(req.body || {});
    const pe = await locate(req);
    const [exercises, { ctx }] = await Promise.all([loadExercises(pool), buildContext(pool, req.user.id)]);
    const current = exercises.find((e) => e.id === pe.exercise_id);
    const sib = await pool.query('SELECT exercise_id FROM planned_exercises WHERE session_id = $1', [pe.sid]);
    const options = findSubstitutes(current, exercises, ctx, sib.rows.map((x) => x.exercise_id));
    const next = body.exercise_id ? options.find((o) => o.id === body.exercise_id) : options[0];
    if (!next) throw new HttpError(409, body.exercise_id ? 'That exercise is not a safe substitute for you.' : 'No suitable substitute is available with your profile and equipment.', 'no_substitute');

    const isTime = next.mode === 'time';
    await pool.query(
      `UPDATE planned_exercises SET exercise_id=$1, substituted_from=COALESCE(substituted_from,$2), target_load=NULL,
       reps=$3, duration_sec=$4, notes=$5 WHERE id=$6`,
      [next.id, pe.exercise_id, isTime ? null : pe.reps || 10, isTime ? next.default_duration_sec || 40 : null, `Substituted for ${current.name}.`, pe.id]
    );
    res.json({ plan: await loadPlan(pool, Number(req.params.id)) });
  }));

  return r;
};
