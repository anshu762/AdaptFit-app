const { num } = require('../utils/helpers');
const { GENERATOR_VERSION } = require('./planGenerator');

const json = (v, fallback) => {
  if (v === null || v === undefined) return fallback;
  if (typeof v === 'string') {
    try { return JSON.parse(v); } catch (_) { return fallback; }
  }
  return v;
};

function mapExercise(r) {
  return {
    id: r.id,
    slug: r.slug,
    name: r.name,
    sport_tags: json(r.sport_tags, []),
    equipment_needed: json(r.equipment_needed, []),
    abilities_required: json(r.abilities_required, {}),
    body_region: r.body_region,
    joints_loaded: json(r.joints_loaded, []),
    pattern: r.pattern,
    mode: r.mode,
    difficulty: Number(r.difficulty),
    default_duration_sec: r.default_duration_sec == null ? null : Number(r.default_duration_sec),
    instructions: r.instructions,
    coach_reviewed: !!r.coach_reviewed,
    active: r.active !== false,
  };
}

async function loadExercises(db) {
  const { rows } = await db.query('SELECT * FROM exercises WHERE active = true ORDER BY name');
  return rows.map(mapExercise);
}

async function loadAthlete(db, userId) {
  const [p, a, eq] = await Promise.all([
    db.query('SELECT * FROM athlete_profiles WHERE user_id = $1', [userId]),
    db.query('SELECT * FROM ability_profiles WHERE user_id = $1', [userId]),
    db.query(
      `SELECT e.id, e.slug, e.name, e.is_custom, e.equivalent_slug FROM user_equipment ue
       JOIN equipment e ON e.id = ue.equipment_id WHERE ue.user_id = $1 ORDER BY e.name`,
      [userId]
    ),
  ]);
  const profile = p.rows[0]
    ? { sport: p.rows[0].sport, goal: p.rows[0].goal, experience: p.rows[0].experience, days_per_week: Number(p.rows[0].days_per_week), session_minutes: Number(p.rows[0].session_minutes) }
    : null;
  const ability = a.rows[0]
    ? {
        mobility_type: a.rows[0].mobility_type,
        limitations: json(a.rows[0].limitations, {}),
        pain_areas: json(a.rows[0].pain_areas, []),
        excluded_exercise_ids: json(a.rows[0].excluded_exercise_ids, []),
      }
    : null;
  return { profile, ability, equipment: eq.rows };
}

/** Builds the eligibility context for an athlete. */
async function buildContext(db, userId) {
  const { profile, ability, equipment } = await loadAthlete(db, userId);
  const slugs = new Set();
  for (const e of equipment) {
    if (!e.is_custom) slugs.add(e.slug);
    if (e.equivalent_slug) slugs.add(e.equivalent_slug);
  }
  const all = await db.query('SELECT slug, name FROM equipment WHERE is_custom = false');
  const ctx = {
    abilities: (ability && ability.limitations) || {},
    painAreas: (ability && ability.pain_areas) || [],
    excludedIds: new Set(((ability && ability.excluded_exercise_ids) || []).map(Number)),
    equipment: slugs,
    experience: (profile && profile.experience) || 'beginner',
    equipmentNames: Object.fromEntries(all.rows.map((r) => [r.slug, r.name])),
  };
  return { profile, ability, equipment, ctx };
}

/** Inserts a brand-new plan row set. Existing plans are never modified (versioning). */
async function insertPlan(client, userId, weekStart, generated, { goal, source = 'generated', adaptation = null }) {
  const v = await client.query('SELECT COALESCE(MAX(version), 0) AS v FROM plans WHERE user_id = $1 AND week_start = $2', [userId, weekStart]);
  const version = Number(v.rows[0].v) + 1;
  const ins = await client.query(
    `INSERT INTO plans (user_id, week_start, version, generator_version, goal, source, warnings, adaptation)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id`,
    [userId, weekStart, version, generated.generator_version || GENERATOR_VERSION, goal, source, JSON.stringify(generated.warnings || []), adaptation ? JSON.stringify(adaptation) : null]
  );
  const planId = ins.rows[0].id;
  for (const s of generated.sessions) {
    const sr = await client.query(
      'INSERT INTO planned_sessions (plan_id, day_index, title, focus, est_minutes) VALUES ($1,$2,$3,$4,$5) RETURNING id',
      [planId, s.day_index, s.title, s.focus, s.est_minutes]
    );
    for (const e of s.exercises) {
      await client.query(
        `INSERT INTO planned_exercises (session_id, exercise_id, position, sets, reps, duration_sec, target_load, target_rpe, rest_sec, notes)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
        [sr.rows[0].id, e.exercise_id, e.position, e.sets, e.reps, e.duration_sec, e.target_load, e.target_rpe, e.rest_sec, e.notes]
      );
    }
  }
  return planId;
}

async function loadPlan(db, planId) {
  const p = await db.query('SELECT * FROM plans WHERE id = $1', [planId]);
  if (!p.rows[0]) return null;
  const row = p.rows[0];
  const s = await db.query('SELECT * FROM planned_sessions WHERE plan_id = $1 ORDER BY day_index, id', [planId]);
  const ids = s.rows.map((r) => r.id);
  let pe = [];
  if (ids.length) {
    const r = await db.query(
      `SELECT pe.*, x.name AS exercise_name, x.pattern, x.mode, x.body_region, x.instructions, x.equipment_needed
       FROM planned_exercises pe JOIN exercises x ON x.id = pe.exercise_id
       WHERE pe.session_id IN (${ids.map((_, i) => `$${i + 1}`).join(',')}) ORDER BY pe.session_id, pe.position`,
      ids
    );
    pe = r.rows;
  }
  return {
    id: row.id,
    user_id: row.user_id,
    week_start: row.week_start,
    version: Number(row.version),
    generator_version: row.generator_version,
    goal: row.goal,
    source: row.source,
    warnings: json(row.warnings, []),
    adaptation: json(row.adaptation, null),
    created_at: row.created_at,
    sessions: s.rows.map((sr) => ({
      id: sr.id,
      day_index: Number(sr.day_index),
      title: sr.title,
      focus: sr.focus,
      est_minutes: Number(sr.est_minutes),
      exercises: pe
        .filter((e) => e.session_id === sr.id)
        .map((e) => ({
          id: e.id,
          exercise_id: e.exercise_id,
          name: e.exercise_name,
          pattern: e.pattern,
          mode: e.mode,
          body_region: e.body_region,
          instructions: e.instructions,
          position: Number(e.position),
          sets: Number(e.sets),
          reps: num(e.reps),
          duration_sec: num(e.duration_sec),
          target_load: num(e.target_load),
          target_rpe: Number(e.target_rpe),
          rest_sec: Number(e.rest_sec),
          substituted_from: e.substituted_from,
          notes: e.notes,
        })),
    })),
  };
}

/** Latest plan = highest week_start, then highest version. */
async function latestPlanId(db, userId) {
  const { rows } = await db.query('SELECT id FROM plans WHERE user_id = $1 ORDER BY week_start DESC, version DESC LIMIT 1', [userId]);
  return rows[0] ? rows[0].id : null;
}

async function loadLogs(db, userId, { from = null, limit = 500 } = {}) {
  const params = [userId];
  let where = 'user_id = $1';
  if (from) {
    params.push(from);
    where += ' AND date >= $2';
  }
  const logs = await db.query(`SELECT * FROM workout_logs WHERE ${where} ORDER BY date DESC, id DESC LIMIT ${Number(limit)}`, params);
  if (!logs.rows.length) return [];
  const ids = logs.rows.map((l) => l.id);
  const sets = await db.query(
    `SELECT * FROM set_logs WHERE workout_log_id IN (${ids.map((_, i) => `$${i + 1}`).join(',')}) ORDER BY workout_log_id, exercise_id, set_number`,
    ids
  );
  return logs.rows.map((l) => ({
    id: l.id,
    session_id: l.session_id,
    date: l.date,
    rpe: Number(l.rpe),
    pain_flag: !!l.pain_flag,
    notes: l.notes,
    duration_min: num(l.duration_min),
    sets: sets.rows
      .filter((s) => s.workout_log_id === l.id)
      .map((s) => ({ id: s.id, exercise_id: s.exercise_id, planned_exercise_id: s.planned_exercise_id, set_number: Number(s.set_number), reps: num(s.reps), load: num(s.load), duration_sec: num(s.duration_sec) })),
  }));
}

module.exports = { json, mapExercise, loadExercises, loadAthlete, buildContext, insertPlan, loadPlan, latestPlanId, loadLogs };
