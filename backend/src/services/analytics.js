const { addDays, weekStartOf, todayISO } = require('../utils/helpers');

const epley = (load, reps) => load * (1 + reps / 30);
const r1 = (n) => Math.round(n * 10) / 10;

/**
 * logs  = [{ id, date, rpe, pain_flag, session_id, sets:[{exercise_id, reps, load, duration_sec}] }]
 * plans = latest version of each week: [{ week_start, planned_sessions }]
 * names = { exerciseId: name }
 */
function buildSummary({ logs, plannedByWeek, names, weeks = 8, today = todayISO() }) {
  const thisWeek = weekStartOf(today);
  const weekStarts = [];
  for (let i = weeks - 1; i >= 0; i--) weekStarts.push(addDays(thisWeek, -7 * i));

  const weekly = weekStarts.map((ws) => {
    const end = addDays(ws, 6);
    const inWeek = logs.filter((l) => l.date >= ws && l.date <= end);
    const sets = inWeek.flatMap((l) => l.sets);
    const planned = plannedByWeek[ws] || 0;
    const sessionsDone = new Set(inWeek.map((l) => l.session_id ?? `free-${l.id}`)).size;
    return {
      week_start: ws,
      sessions: inWeek.length,
      planned_sessions: planned,
      consistency: planned ? Math.min(1, r1(sessionsDone / planned * 100) / 100) : inWeek.length ? 1 : 0,
      total_sets: sets.length,
      total_reps: sets.reduce((t, s) => t + (Number(s.reps) || 0), 0),
      tonnage: Math.round(sets.reduce((t, s) => t + (Number(s.reps) || 0) * (Number(s.load) || 0), 0)),
      avg_rpe: inWeek.length ? r1(inWeek.reduce((t, l) => t + Number(l.rpe), 0) / inWeek.length) : null,
      pain_events: inWeek.filter((l) => l.pain_flag).length,
    };
  });

  // Strength trend (estimated 1RM) and personal bests per exercise.
  const byEx = {};
  for (const l of [...logs].sort((a, b) => a.date.localeCompare(b.date))) {
    for (const s of l.sets) {
      const id = s.exercise_id;
      const e = (byEx[id] = byEx[id] || { points: {}, bestLoad: null, bestReps: null, bestDuration: null });
      const load = Number(s.load) || 0;
      const reps = Number(s.reps) || 0;
      const dur = Number(s.duration_sec) || 0;
      if (load > 0 && reps > 0) {
        const v = epley(load, reps);
        if (!e.points[l.date] || v > e.points[l.date]) e.points[l.date] = v;
        if (!e.bestLoad || load > e.bestLoad.value) e.bestLoad = { value: load, reps, date: l.date };
      } else if (reps > 0 && (!e.bestReps || reps > e.bestReps.value)) {
        e.bestReps = { value: reps, date: l.date };
      }
      if (dur > 0 && (!e.bestDuration || dur > e.bestDuration.value)) e.bestDuration = { value: dur, date: l.date };
    }
  }

  const strength = [];
  const personal_bests = [];
  for (const [id, e] of Object.entries(byEx)) {
    const pts = Object.entries(e.points).map(([date, v]) => ({ date, e1rm: r1(v) }));
    if (pts.length) strength.push({ exercise_id: Number(id), name: names[id] || `Exercise ${id}`, points: pts });
    if (e.bestLoad) personal_bests.push({ exercise_id: Number(id), name: names[id], type: 'load', value: e.bestLoad.value, unit: 'kg', reps: e.bestLoad.reps, date: e.bestLoad.date });
    else if (e.bestReps) personal_bests.push({ exercise_id: Number(id), name: names[id], type: 'reps', value: e.bestReps.value, unit: 'reps', date: e.bestReps.date });
    if (e.bestDuration && !e.bestLoad) personal_bests.push({ exercise_id: Number(id), name: names[id], type: 'duration', value: e.bestDuration.value, unit: 'sec', date: e.bestDuration.date });
  }
  strength.sort((a, b) => b.points.length - a.points.length);
  personal_bests.sort((a, b) => b.date.localeCompare(a.date));

  // Streak: consecutive weeks (ending this or last week) with at least one workout.
  let streak = 0;
  for (let i = weekly.length - 1; i >= 0; i--) {
    if (weekly[i].sessions > 0) streak += 1;
    else if (i === weekly.length - 1) continue; // current week may still be empty
    else break;
  }

  const recent = weekly.slice(-4);
  const plannedRecent = recent.reduce((t, w) => t + w.planned_sessions, 0);
  const doneRecent = recent.reduce((t, w) => t + Math.min(w.sessions, w.planned_sessions || w.sessions), 0);

  return {
    weekly,
    strength: strength.slice(0, 6),
    personal_bests: personal_bests.slice(0, 12),
    consistency_4w: plannedRecent ? r1((doneRecent / plannedRecent) * 100) / 100 : 0,
    streak_weeks: streak,
    total_workouts: logs.length,
    last_workout: logs.length ? [...logs].sort((a, b) => b.date.localeCompare(a.date))[0].date : null,
    pain_events_4w: recent.reduce((t, w) => t + w.pain_events, 0),
  };
}

module.exports = { buildSummary };
