const { evaluateExercise } = require('./eligibility');
const { hashString, mulberry32, clamp } = require('../utils/helpers');

/** Bump when rules change. Stored on every plan so old plans stay explainable. */
const GENERATOR_VERSION = '1.0.0';

const DAY_SLOTS = { 1: [0], 2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4], 5: [0, 1, 2, 4, 5], 6: [0, 1, 2, 3, 4, 5] };
const EXP_INDEX = { beginner: 0, intermediate: 1, advanced: 2 };

// Prescription by goal, indexed [beginner, intermediate, advanced].
const RX = {
  strength: { reps: [6, 6, 5], sets: [2, 3, 4], rest: 120, rpe: [6, 7, 8] },
  power: { reps: [5, 5, 5], sets: [2, 3, 4], rest: 90, rpe: [6, 7, 7] },
  endurance: { reps: [12, 15, 15], sets: [2, 3, 3], rest: 45, rpe: [5, 6, 7] },
  muscle_gain: { reps: [10, 10, 10], sets: [2, 3, 4], rest: 75, rpe: [6, 7, 8] },
  general_fitness: { reps: [10, 10, 12], sets: [2, 3, 3], rest: 60, rpe: [5, 6, 7] },
  mobility: { reps: [10, 10, 10], sets: [2, 2, 3], rest: 30, rpe: [4, 5, 5] },
};

const ARCHETYPES = {
  UPPER_PUSH: { title: 'Upper body: push focus', slots: [['push_horizontal'], ['push_vertical', 'push_horizontal'], ['pull_horizontal'], ['shoulder_health'], ['accessory'], ['core_anti_rotation', 'trunk_stability']] },
  UPPER_PULL: { title: 'Upper body: pull focus', slots: [['pull_vertical', 'pull_horizontal'], ['pull_horizontal'], ['push_horizontal'], ['shoulder_health'], ['accessory'], ['grip', 'accessory']] },
  TRUNK_LOWER: { title: 'Trunk and lower body', slots: [['hinge', 'lower_push'], ['lower_push', 'hinge'], ['core_anti_rotation', 'core_rotation'], ['core_anti_extension', 'trunk_stability'], ['trunk_stability'], ['grip', 'accessory']] },
  CONDITIONING: { title: 'Conditioning', slots: [['conditioning'], ['conditioning'], ['core_rotation', 'core_anti_rotation'], ['shoulder_health'], ['mobility']] },
  POWER: { title: 'Power', slots: [['power_throw'], ['power_throw'], ['push_horizontal'], ['core_rotation'], ['pull_horizontal'], ['shoulder_health']] },
  FULL_BODY: { title: 'Full body', slots: [['push_horizontal'], ['pull_horizontal'], ['core_anti_rotation', 'trunk_stability'], ['hinge', 'lower_push', 'accessory'], ['conditioning'], ['shoulder_health']] },
  RECOVERY: { title: 'Mobility and recovery', slots: [['mobility'], ['mobility'], ['mobility'], ['shoulder_health'], ['trunk_stability'], ['mobility']] },
};

const GOAL_SEQUENCE = {
  strength: ['UPPER_PUSH', 'UPPER_PULL', 'TRUNK_LOWER', 'FULL_BODY', 'CONDITIONING', 'RECOVERY'],
  power: ['POWER', 'UPPER_PULL', 'TRUNK_LOWER', 'UPPER_PUSH', 'CONDITIONING', 'RECOVERY'],
  endurance: ['CONDITIONING', 'FULL_BODY', 'CONDITIONING', 'UPPER_PULL', 'CONDITIONING', 'RECOVERY'],
  muscle_gain: ['UPPER_PUSH', 'UPPER_PULL', 'TRUNK_LOWER', 'UPPER_PUSH', 'UPPER_PULL', 'RECOVERY'],
  general_fitness: ['FULL_BODY', 'CONDITIONING', 'UPPER_PULL', 'TRUNK_LOWER', 'UPPER_PUSH', 'RECOVERY'],
  mobility: ['RECOVERY', 'FULL_BODY', 'RECOVERY', 'TRUNK_LOWER', 'RECOVERY', 'CONDITIONING'],
};

const FALLBACK_PATTERNS = ['mobility', 'trunk_stability', 'shoulder_health', 'accessory', 'core_anti_rotation'];

function archetypesFor(goal, days) {
  const seq = GOAL_SEQUENCE[goal] || GOAL_SEQUENCE.general_fitness;
  if (days <= 2) {
    if (goal === 'mobility') return Array(days).fill('RECOVERY');
    if (goal === 'power') return ['POWER', 'FULL_BODY'].slice(0, days);
    return Array(days).fill('FULL_BODY');
  }
  return seq.slice(0, days);
}

function exerciseCount(minutes) {
  return clamp(Math.round((minutes - 10) / 6), 3, 8);
}

/** Estimated minutes for one prescribed exercise, including rest. */
function estMinutes(pe) {
  const work = pe.duration_sec ? pe.duration_sec : (pe.reps || 10) * 4;
  return (pe.sets * (work + pe.rest_sec)) / 60;
}

/**
 * Pure function: builds one week of sessions.
 *
 * profile   = { goal, experience, days_per_week, session_minutes, sport }
 * ctx       = eligibility context (see evaluateExercise)
 * exercises = full active catalogue
 * opts      = { seed, previousExerciseIds?: Set, targets?: {exerciseId: {load, reps, sets, duration_sec}},
 *               setsAdjust?: number }
 */
function generatePlan(profile, ctx, exercises, opts = {}) {
  const warnings = [];
  const expIdx = EXP_INDEX[profile.experience] ?? 0;
  const rx = RX[profile.goal] || RX.general_fitness;
  const days = clamp(Number(profile.days_per_week) || 3, 1, 6);
  const rng = mulberry32(hashString(String(opts.seed ?? 'adaptfit')));
  const previous = opts.previousExerciseIds || new Set();
  const targets = opts.targets || {};
  const sportTag = profile.sport || 'general_fitness';

  const eligible = exercises.filter((e) => e.active !== false && evaluateExercise(e, ctx).eligible);
  if (eligible.length === 0) {
    warnings.push('no_eligible_exercises');
    return { sessions: [], warnings, generator_version: GENERATOR_VERSION };
  }

  const weekUse = new Map();
  const sessions = [];
  const arche = archetypesFor(profile.goal, days);
  const dayIdx = DAY_SLOTS[days];
  const n = exerciseCount(Number(profile.session_minutes) || 45);

  function pick(patterns, usedInSession) {
    const pool = eligible.filter((e) => patterns.includes(e.pattern) && !usedInSession.has(e.id));
    if (pool.length === 0) return null;
    let best = null;
    let bestScore = -Infinity;
    for (const e of pool) {
      const score =
        ((e.sport_tags || []).includes(sportTag) ? 2 : 0) +
        (previous.has(e.id) ? 3 : 0) +
        rng() * 1.5 -
        2 * (weekUse.get(e.id) || 0);
      if (score > bestScore) {
        best = e;
        bestScore = score;
      }
    }
    return best;
  }

  arche.forEach((key, i) => {
    const def = ARCHETYPES[key];
    const used = new Set();
    const chosen = [];

    for (const patterns of def.slots) {
      if (chosen.length >= n) break;
      const e = pick(patterns, used);
      if (e) {
        used.add(e.id);
        chosen.push(e);
      }
    }
    // Top up with safe, low-load work (mobility, trunk, shoulder health) until the session is a sensible length.
    const wanted = Math.max(3, n - 1);
    for (const p of FALLBACK_PATTERNS) {
      while (chosen.length < wanted) {
        const e = pick([p], used);
        if (!e) break;
        used.add(e.id);
        chosen.push(e);
      }
    }
    if (chosen.length === 0) {
      warnings.push(`session_skipped_${i + 1}`);
      return;
    }

    const planned = chosen.map((e, pos) => {
      const isTime = e.mode === 'time';
      const base = {
        exercise_id: e.id,
        position: pos,
        sets: clamp(rx.sets[expIdx], 1, 5),
        reps: isTime ? null : rx.reps[expIdx],
        duration_sec: isTime ? Math.round(((e.default_duration_sec || 40) * [0.75, 1, 1.25][expIdx]) / 5) * 5 : null,
        target_load: null,
        target_rpe: rx.rpe[expIdx],
        rest_sec: rx.rest,
        notes: null,
      };
      if (e.pattern === 'mobility') {
        base.sets = Math.min(base.sets, 2);
        base.rest_sec = 15;
        base.target_rpe = 3;
      }
      if (e.pattern === 'power_throw') base.reps = Math.min(base.reps || 5, 6);
      if (e.pattern === 'conditioning') base.target_rpe = Math.min(8, rx.rpe[expIdx] + 1);
      if (opts.setsAdjust) base.sets = clamp(base.sets + opts.setsAdjust, 1, 5);

      const t = targets[e.id];
      if (t) {
        if (t.sets != null) base.sets = clamp(t.sets, 1, 6);
        if (t.reps != null && !isTime) base.reps = t.reps;
        if (t.duration_sec != null && isTime) base.duration_sec = t.duration_sec;
        if (t.load != null) base.target_load = t.load;
        if (t.note) base.notes = t.note;
      }
      if (base.target_load == null && !isTime && e.equipment_needed.some((q) => ['dumbbells', 'barbell', 'kettlebell', 'cable_machine', 'ankle_weights'].includes(q))) {
        base.notes = base.notes || `Pick a load that feels like effort ${base.target_rpe} out of 10.`;
      }
      weekUse.set(e.id, (weekUse.get(e.id) || 0) + 1);
      return base;
    });

    sessions.push({
      day_index: dayIdx[i],
      title: def.title,
      focus: key,
      est_minutes: Math.round(planned.reduce((s, p) => s + estMinutes(p), 0) + 8),
      exercises: planned,
    });
  });

  if (sessions.length < days || sessions.some((s) => s.exercises.length < 3)) warnings.push('limited_exercise_options');
  return { sessions, warnings, generator_version: GENERATOR_VERSION };
}

/**
 * Candidate substitutes: same movement pattern first, then same body region.
 * Obeys every eligibility rule and never duplicates something already in the session.
 */
function findSubstitutes(current, exercises, ctx, sessionExerciseIds) {
  const taken = new Set(sessionExerciseIds);
  const options = exercises.filter(
    (e) => e.active !== false && e.id !== current.id && !taken.has(e.id) && evaluateExercise(e, ctx).eligible
  );
  const rank = (e) => (e.pattern === current.pattern ? 0 : e.body_region === current.body_region ? 1 : 2);
  return options
    .filter((e) => rank(e) < 2)
    .sort((a, b) => rank(a) - rank(b) || Math.abs(a.difficulty - current.difficulty) - Math.abs(b.difficulty - current.difficulty) || a.name.localeCompare(b.name));
}

module.exports = { generatePlan, findSubstitutes, GENERATOR_VERSION, RX, ARCHETYPES, DAY_SLOTS };
