const { roundTo, clamp } = require('../utils/helpers');

/**
 * Progression rules (conservative by design):
 *   - Any pain flag      -> HOLD: no progression, one fewer set on 3+ set exercises, suggest a professional.
 *   - Completion < 60%   -> REDUCE: one fewer set, hold load.
 *   - Avg RPE >= target + 1.5 -> DELOAD: 10% lighter.
 *   - Avg RPE <  target and completion >= 85% -> PROGRESS: +5% load (min 0.5 kg) or +1 rep / +10% time. Max +10%.
 *   - Otherwise          -> MAINTAIN.
 *
 * plan = { sessions: [{ id, exercises: [{ exercise_id, sets, reps, duration_sec, target_load, target_rpe }] }] }
 * logs = [{ session_id, rpe, pain_flag, date, sets: [{ exercise_id, reps, load, duration_sec }] }]
 */
const MODES = { PROGRESS: 'progress', MAINTAIN: 'maintain', DELOAD: 'deload', REDUCE: 'reduce_volume', HOLD_PAIN: 'hold_pain', NO_DATA: 'insufficient_data' };

const mean = (a) => (a.length ? a.reduce((s, v) => s + v, 0) / a.length : 0);

function computeAdaptation(plan, logs) {
  const sessionIds = new Set(plan.sessions.map((s) => s.id));
  const planLogs = logs.filter((l) => sessionIds.has(l.session_id));
  if (planLogs.length === 0) {
    return { mode: MODES.NO_DATA, reasons: ['No workouts logged for this plan yet.'], perExercise: {}, stats: null, needsProfessional: false };
  }

  const loggedSessionIds = new Set(planLogs.map((l) => l.session_id));
  const plannedSets = plan.sessions.filter((s) => loggedSessionIds.has(s.id)).reduce((t, s) => t + s.exercises.reduce((u, e) => u + e.sets, 0), 0);
  const plannedAll = plan.sessions.reduce((t, s) => t + s.exercises.reduce((u, e) => u + e.sets, 0), 0);
  const doneSets = planLogs.reduce((t, l) => t + l.sets.length, 0);
  const sessionCompletion = plan.sessions.length ? loggedSessionIds.size / plan.sessions.length : 0;
  const setCompletion = plannedSets ? clamp(doneSets / plannedSets, 0, 1) : 0;
  const completion = Math.min(sessionCompletion, 1) * 0.5 + setCompletion * 0.5;

  const targetRpes = plan.sessions.filter((s) => loggedSessionIds.has(s.id)).flatMap((s) => s.exercises.map((e) => Number(e.target_rpe)));
  const avgTarget = mean(targetRpes);
  const avgRpe = mean(planLogs.map((l) => Number(l.rpe)));
  const pain = planLogs.some((l) => l.pain_flag);

  let mode;
  const reasons = [];
  if (pain) {
    mode = MODES.HOLD_PAIN;
    reasons.push('You flagged pain, so loads are held and volume is trimmed. Please consider speaking with a physiotherapist, doctor or qualified coach before progressing.');
  } else if (completion < 0.6) {
    mode = MODES.REDUCE;
    reasons.push('You completed less than 60% of the plan, so next week trims one set and keeps loads the same.');
  } else if (avgRpe >= avgTarget + 1.5) {
    mode = MODES.DELOAD;
    reasons.push('Sessions felt much harder than planned, so loads drop about 10% for a recovery week.');
  } else if (avgRpe < avgTarget && completion >= 0.85) {
    mode = MODES.PROGRESS;
    reasons.push('Sessions felt easier than planned and you completed nearly everything, so we are progressing gently.');
  } else {
    mode = MODES.MAINTAIN;
    reasons.push('Effort and completion are on target, so we are keeping next week the same.');
  }

  // Most recent logged performance per exercise.
  const sortedLogs = [...planLogs].sort((a, b) => String(a.date).localeCompare(String(b.date)) || (a.id || 0) - (b.id || 0));
  const last = {};
  for (const l of sortedLogs) {
    const byEx = {};
    for (const s of l.sets) (byEx[s.exercise_id] = byEx[s.exercise_id] || []).push(s);
    for (const [id, sets] of Object.entries(byEx)) last[id] = sets;
  }

  const perExercise = {};
  for (const s of plan.sessions) {
    for (const e of s.exercises) {
      const performed = last[e.exercise_id];
      const loads = (performed || []).map((p) => Number(p.load)).filter((x) => x > 0);
      const lastLoad = loads.length ? Math.max(...loads) : e.target_load != null ? Number(e.target_load) : null;
      const out = { sets: e.sets, reps: e.reps, duration_sec: e.duration_sec, load: lastLoad };

      switch (mode) {
        case MODES.PROGRESS:
          if (e.duration_sec) {
            out.duration_sec = clamp(roundTo(e.duration_sec * 1.1, 5), e.duration_sec + 5, 600);
          } else if (lastLoad && lastLoad > 0) {
            const step = Math.max(0.5, roundTo(lastLoad * 0.05, 0.5));
            out.load = Math.min(lastLoad + step, roundTo(lastLoad * 1.1, 0.5));
          } else if (e.reps) {
            out.reps = Math.min(e.reps + 1, 20);
          }
          break;
        case MODES.DELOAD:
          if (lastLoad) out.load = roundTo(lastLoad * 0.9, 0.5);
          if (e.duration_sec) out.duration_sec = Math.max(10, roundTo(e.duration_sec * 0.9, 5));
          break;
        case MODES.REDUCE:
          out.sets = Math.max(1, e.sets - 1);
          break;
        case MODES.HOLD_PAIN:
          if (e.sets >= 3) out.sets = e.sets - 1;
          out.note = 'Progression paused after a pain flag. Stop if pain returns.';
          break;
        default:
          break;
      }
      perExercise[e.exercise_id] = out;
    }
  }

  return {
    mode,
    reasons,
    perExercise,
    needsProfessional: pain,
    stats: { completion: Math.round(completion * 100) / 100, avgRpe: Math.round(avgRpe * 10) / 10, avgTargetRpe: Math.round(avgTarget * 10) / 10, workouts: planLogs.length, plannedSets: plannedAll, doneSets },
  };
}

module.exports = { computeAdaptation, MODES };
