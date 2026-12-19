const express = require('express');
const { z } = require('zod');
const { HttpError, asyncHandler, todayISO, addDays, isISODate } = require('../utils/helpers');
const { withTx } = require('../db/pool');
const { loadLogs, loadExercises } = require('../services/store');
const { athleteSummary } = require('../services/summary');

const PAIN_ADVICE =
  'You flagged pain. Progression is paused. Please stop any movement that hurts and consider speaking with a physiotherapist, doctor or qualified coach before continuing.';

const setSchema = z.object({
  exercise_id: z.number().int(),
  planned_exercise_id: z.number().int().nullable().optional(),
  set_number: z.number().int().min(1).max(30),
  reps: z.number().int().min(0).max(300).nullable().optional(),
  load: z.number().min(0).max(1000).nullable().optional(),
  duration_sec: z.number().int().min(0).max(14400).nullable().optional(),
});

const workoutSchema = z.object({
  session_id: z.number().int().nullable().optional(),
  date: z.string().optional(),
  rpe: z.number().min(1, 'Effort must be 1 to 10').max(10, 'Effort must be 1 to 10'),
  pain_flag: z.boolean().default(false),
  notes: z.string().max(1000).nullable().optional(),
  duration_min: z.number().int().min(1).max(600).nullable().optional(),
  sets: z.array(setSchema).min(1, 'Log at least one set').max(200),
});

module.exports = ({ pool, auth }) => {
  const r = express.Router();
  r.use(auth);

  async function withNames(logs) {
    const names = Object.fromEntries((await loadExercises(pool)).map((e) => [e.id, e.name]));
    return logs.map((l) => ({ ...l, sets: l.sets.map((s) => ({ ...s, exercise_name: names[s.exercise_id] })) }));
  }

  r.post('/', asyncHandler(async (req, res) => {
    const b = workoutSchema.parse(req.body);
    const date = b.date || todayISO();
    if (!isISODate(date)) throw new HttpError(400, 'date must be YYYY-MM-DD', 'validation');
    if (date > addDays(todayISO(), 1)) throw new HttpError(400, 'Workout date cannot be in the future.', 'validation');

    if (b.session_id != null) {
      const q = await pool.query('SELECT 1 FROM planned_sessions s JOIN plans p ON p.id = s.plan_id WHERE s.id = $1 AND p.user_id = $2', [b.session_id, req.user.id]);
      if (!q.rows[0]) throw new HttpError(404, 'Session not found.', 'not_found');
    }
    const exIds = [...new Set(b.sets.map((s) => s.exercise_id))];
    const known = await pool.query(`SELECT id FROM exercises WHERE id IN (${exIds.map((_, i) => `$${i + 1}`).join(',')})`, exIds);
    if (known.rows.length !== exIds.length) throw new HttpError(400, 'Unknown exercise in sets.', 'validation');

    // Personal bests: compare with earlier loads BEFORE inserting this workout.
    const prior = await pool.query(
      `SELECT sl.exercise_id, MAX(sl.load) AS best FROM set_logs sl JOIN workout_logs w ON w.id = sl.workout_log_id
       WHERE w.user_id = $1 AND sl.exercise_id IN (${exIds.map((_, i) => `$${i + 2}`).join(',')}) GROUP BY sl.exercise_id`,
      [req.user.id, ...exIds]
    );
    const priorBest = Object.fromEntries(prior.rows.map((x) => [x.exercise_id, Number(x.best) || 0]));
    const pbs = [];
    for (const id of exIds) {
      const top = Math.max(0, ...b.sets.filter((s) => s.exercise_id === id).map((s) => s.load || 0));
      if (priorBest[id] > 0 && top > priorBest[id]) pbs.push({ exercise_id: id, load: top, previous: priorBest[id] });
    }

    const logId = await withTx(pool, async (c) => {
      const ins = await c.query(
        'INSERT INTO workout_logs (user_id, session_id, date, rpe, pain_flag, notes, duration_min) VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id',
        [req.user.id, b.session_id ?? null, date, b.rpe, b.pain_flag, b.notes ?? null, b.duration_min ?? null]
      );
      const id = ins.rows[0].id;
      for (const s of b.sets) {
        await c.query(
          'INSERT INTO set_logs (workout_log_id, exercise_id, planned_exercise_id, set_number, reps, load, duration_sec) VALUES ($1,$2,$3,$4,$5,$6,$7)',
          [id, s.exercise_id, s.planned_exercise_id ?? null, s.set_number, s.reps ?? null, s.load ?? null, s.duration_sec ?? null]
        );
      }
      return id;
    });

    const [saved] = await withNames((await loadLogs(pool, req.user.id, { limit: 1 })).filter((l) => l.id === logId));
    res.status(201).json({ workout: saved, personal_bests: pbs, advice: b.pain_flag ? PAIN_ADVICE : null });
  }));

  r.get('/', asyncHandler(async (req, res) => {
    const q = z.object({ limit: z.coerce.number().int().min(1).max(100).default(30), offset: z.coerce.number().int().min(0).default(0) }).parse(req.query);
    const all = await loadLogs(pool, req.user.id, { limit: q.limit + q.offset });
    res.json({ workouts: await withNames(all.slice(q.offset, q.offset + q.limit)) });
  }));

  r.get('/:id', asyncHandler(async (req, res) => {
    const id = Number(req.params.id);
    const all = await loadLogs(pool, req.user.id, { limit: 2000 });
    const found = all.find((l) => l.id === id);
    if (!found) throw new HttpError(404, 'Workout not found.', 'not_found');
    res.json({ workout: (await withNames([found]))[0] });
  }));

  r.delete('/:id', asyncHandler(async (req, res) => {
    const id = Number(req.params.id);
    await withTx(pool, async (c) => {
      const own = await c.query('SELECT 1 FROM workout_logs WHERE id = $1 AND user_id = $2', [id, req.user.id]);
      if (!own.rows[0]) throw new HttpError(404, 'Workout not found.', 'not_found');
      await c.query('DELETE FROM set_logs WHERE workout_log_id = $1', [id]);
      await c.query('DELETE FROM workout_logs WHERE id = $1', [id]);
    });
    res.json({ ok: true });
  }));

  return r;
};

module.exports.PAIN_ADVICE = PAIN_ADVICE;
module.exports.athleteSummary = athleteSummary;
