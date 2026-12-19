const { computeAdaptation, MODES } = require('../src/services/adaptation');
const { buildSummary } = require('../src/services/analytics');

// One plan: two sessions. Exercise 1 is loaded (20 kg x 8, 3 sets), 2 is bodyweight reps, 3 is timed.
function plan() {
  return {
    sessions: [
      { id: 10, exercises: [
        { exercise_id: 1, sets: 3, reps: 8, duration_sec: null, target_load: 20, target_rpe: 7 },
        { exercise_id: 2, sets: 3, reps: 10, duration_sec: null, target_load: null, target_rpe: 7 },
      ] },
      { id: 11, exercises: [
        { exercise_id: 3, sets: 2, reps: null, duration_sec: 40, target_load: null, target_rpe: 7 },
      ] },
    ],
  };
}
const sets = (id, n, load, reps = 8, dur = null) => Array.from({ length: n }, (_, i) => ({ exercise_id: id, reps: dur ? null : reps, load, duration_sec: dur, set_number: i + 1 }));
function fullWeek({ rpe, pain = false, skipSecond = false, sets1 = 3 }) {
  const logs = [{ id: 1, session_id: 10, date: '2026-12-14', rpe, pain_flag: pain, sets: [...sets(1, sets1, 20), ...sets(2, 3, null, 10)] }];
  if (!skipSecond) logs.push({ id: 2, session_id: 11, date: '2026-12-16', rpe, pain_flag: false, sets: sets(3, 2, null, null, 40) });
  return logs;
}

describe('adaptation rules (simulated logs)', () => {
  test('no logs -> insufficient data', () => {
    expect(computeAdaptation(plan(), []).mode).toBe(MODES.NO_DATA);
  });

  test('RPE below target and full completion -> progress: +5% load, +1 rep, +time', () => {
    const r = computeAdaptation(plan(), fullWeek({ rpe: 5.5 }));
    expect(r.mode).toBe(MODES.PROGRESS);
    expect(r.perExercise[1].load).toBe(21); // 20 -> +5% = 21
    expect(r.perExercise[2].reps).toBe(11);
    expect(r.perExercise[3].duration_sec).toBe(45); // 40s +10% -> 44 -> 45
    expect(r.needsProfessional).toBe(false);
  });

  test('progression never exceeds +10% per week', () => {
    const p = plan();
    p.sessions[0].exercises[0].target_load = 2; // tiny load: min step 0.5 would be 25%
    const logs = fullWeek({ rpe: 5 });
    logs[0].sets = [...sets(1, 3, 2), ...sets(2, 3, null, 10)];
    const r = computeAdaptation(p, logs);
    expect(r.perExercise[1].load).toBeLessThanOrEqual(2.2);
  });

  test('on-target effort -> maintain (no changes)', () => {
    const r = computeAdaptation(plan(), fullWeek({ rpe: 7 }));
    expect(r.mode).toBe(MODES.MAINTAIN);
    expect(r.perExercise[1].load).toBe(20);
    expect(r.perExercise[2].reps).toBe(10);
    expect(r.perExercise[1].sets).toBe(3);
  });

  test('much harder than planned -> deload 10%', () => {
    const r = computeAdaptation(plan(), fullWeek({ rpe: 9 }));
    expect(r.mode).toBe(MODES.DELOAD);
    expect(r.perExercise[1].load).toBe(18);
    expect(r.perExercise[3].duration_sec).toBe(35);
  });

  test('low completion -> trim a set, hold load', () => {
    const logs = [{ id: 1, session_id: 10, date: '2026-12-14', rpe: 5, pain_flag: false, sets: sets(1, 1, 20) }];
    const r = computeAdaptation(plan(), logs);
    expect(r.mode).toBe(MODES.REDUCE);
    expect(r.perExercise[1].sets).toBe(2);
    expect(r.perExercise[1].load).toBe(20);
  });

  test('PAIN: never progresses, even when everything felt easy', () => {
    const r = computeAdaptation(plan(), fullWeek({ rpe: 3, pain: true }));
    expect(r.mode).toBe(MODES.HOLD_PAIN);
    expect(r.needsProfessional).toBe(true);
    expect(r.reasons.join(' ')).toMatch(/physiotherapist|doctor|coach/i);
    expect(r.perExercise[1].load).toBe(20);
    expect(r.perExercise[1].sets).toBe(2); // volume trimmed
    expect(r.perExercise[2].reps).toBe(10); // no rep increase
    expect(r.perExercise[3].duration_sec).toBe(40); // no time increase
  });

  test('uses the heaviest load actually lifted, not the planned load', () => {
    const logs = fullWeek({ rpe: 7 });
    logs[0].sets = [...sets(1, 3, 22.5), ...sets(2, 3, null, 10)];
    expect(computeAdaptation(plan(), logs).perExercise[1].load).toBe(22.5);
  });

  test('ignores logs from other plans', () => {
    const r = computeAdaptation(plan(), [{ id: 9, session_id: 999, date: '2026-12-14', rpe: 5, pain_flag: false, sets: sets(1, 3, 20) }]);
    expect(r.mode).toBe(MODES.NO_DATA);
  });
});

describe('analytics', () => {
  const logs = [
    { id: 1, date: '2026-12-07', rpe: 6, pain_flag: false, session_id: 10, sets: [{ exercise_id: 1, reps: 8, load: 20 }, { exercise_id: 1, reps: 8, load: 20 }] },
    { id: 2, date: '2026-12-14', rpe: 7, pain_flag: true, session_id: 11, sets: [{ exercise_id: 1, reps: 8, load: 22.5 }, { exercise_id: 2, reps: 12, load: null }] },
  ];
  const s = buildSummary({ logs, plannedByWeek: { '2026-12-07': 2, '2026-12-14': 2 }, names: { 1: 'Press', 2: 'Push-up' }, weeks: 4, today: '2026-12-18' });

  test('weekly volume, tonnage, consistency and pain', () => {
    const wk = s.weekly.find((w) => w.week_start === '2026-12-07');
    expect(wk.total_sets).toBe(2);
    expect(wk.tonnage).toBe(320);
    expect(wk.consistency).toBe(0.5);
    expect(s.weekly.find((w) => w.week_start === '2026-12-14').pain_events).toBe(1);
    expect(s.weekly).toHaveLength(4);
  });

  test('strength trend uses estimated 1RM and personal bests are correct', () => {
    expect(s.strength[0].points.map((p) => p.date)).toEqual(['2026-12-07', '2026-12-14']);
    expect(s.strength[0].points[1].e1rm).toBeGreaterThan(s.strength[0].points[0].e1rm);
    const press = s.personal_bests.find((p) => p.exercise_id === 1);
    expect(press.value).toBe(22.5);
    expect(s.personal_bests.find((p) => p.exercise_id === 2).value).toBe(12);
  });

  test('streak counts consecutive active weeks', () => {
    expect(s.streak_weeks).toBe(2);
    expect(s.total_workouts).toBe(2);
  });
});
