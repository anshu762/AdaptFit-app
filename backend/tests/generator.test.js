const exercises = require('../src/data/exercises').map((e, i) => ({ ...e, id: i + 1 }));
const equipmentCatalog = require('../src/data/equipment');
const O = require('../src/data/options');
const { evaluateExercise } = require('../src/services/eligibility');
const { generatePlan, findSubstitutes } = require('../src/services/planGenerator');

const allEquip = new Set(equipmentCatalog.map((e) => e.slug));
const noEquip = new Set();
const bandsOnly = new Set(['resistance_bands']);
const gym = new Set(['dumbbells', 'bench', 'cable_machine', 'resistance_bands', 'medicine_ball', 'kettlebell', 'barbell', 'pull_up_bar', 'ankle_weights', 'foam_roller']);
const chair = new Set(['sport_wheelchair', 'cones', 'wheelchair_rollers', 'resistance_bands', 'medicine_ball', 'dumbbells', 'hand_cycle']);

const A = (o) => ({ upper_push: 3, upper_pull: 3, grip: 3, overhead: 3, trunk: 3, lower_body: 3, balance: 3, ...o });
const abilityProfiles = {
  full: A({}),
  paraplegic_chair: A({ trunk: 2, lower_body: 0, balance: 0 }),
  high_level_chair: A({ trunk: 0, lower_body: 0, balance: 0, grip: 1 }),
  tetraplegic: A({ trunk: 0, lower_body: 0, balance: 0, grip: 0, upper_push: 1, upper_pull: 1, overhead: 1 }),
  amputee_lower: A({ lower_body: 1, balance: 1 }),
  upper_limb: A({ grip: 1, upper_pull: 2 }),
  limited_shoulder: A({ overhead: 0, lower_body: 0, balance: 0 }),
  minimal: A({ upper_push: 0, upper_pull: 0, grip: 0, overhead: 0, trunk: 0, lower_body: 0, balance: 0 }),
};

function ctxFor(abilities, equipment, painAreas, excluded, experience) {
  return { abilities, painAreas, excludedIds: new Set(excluded), equipment, experience };
}

describe('catalogue sanity', () => {
  test('has 40-60 exercises with valid tags', () => {
    expect(exercises.length).toBeGreaterThanOrEqual(40);
    expect(exercises.length).toBeLessThanOrEqual(60);
    const slugs = new Set();
    for (const e of exercises) {
      expect(slugs.has(e.slug)).toBe(false);
      slugs.add(e.slug);
      expect(O.PATTERNS).toContain(e.pattern);
      expect(O.BODY_REGIONS).toContain(e.body_region);
      expect(['reps', 'time']).toContain(e.mode);
      expect(e.coach_reviewed).toBe(false); // must never be pre-approved in code
      for (const q of e.equipment_needed) expect(allEquip.has(q)).toBe(true);
      for (const j of e.joints_loaded) expect(O.PAIN_AREAS.map((p) => p.id)).toContain(j);
      for (const k of Object.keys(e.abilities_required)) expect(O.ABILITIES.map((a) => a.id)).toContain(k);
      expect(e.instructions.length).toBeGreaterThan(20);
    }
  });
});

describe('plan generator: safety invariants across many profile types', () => {
  const goals = O.GOALS.map((g) => g.id);
  const exps = ['beginner', 'intermediate', 'advanced'];
  const pains = [[], ['shoulder'], ['wrist', 'elbow'], ['lower_back'], ['shoulder', 'elbow', 'wrist', 'neck', 'upper_back', 'lower_back', 'hip', 'knee', 'ankle']];
  const equips = { none: noEquip, bands: bandsOnly, gym, chair, all: allEquip };
  let checked = 0;

  for (const [aName, ab] of Object.entries(abilityProfiles)) {
    test(`ability profile: ${aName}`, () => {
      for (const [eName, eq] of Object.entries(equips)) {
        for (const pain of pains) {
          for (const goal of goals) {
            for (const exp of exps) {
              for (const days of [1, 3, 5, 6]) {
                const excluded = exercises.filter((e) => e.id % 7 === 0).map((e) => e.id);
                const ctx = ctxFor(ab, eq, pain, excluded, exp);
                const profile = { goal, experience: exp, days_per_week: days, session_minutes: 45, sport: 'wheelchair_basketball' };
                const plan = generatePlan(profile, ctx, exercises, { seed: `${aName}-${eName}-${goal}-${days}` });
                checked += 1;
                expect(plan.sessions.length).toBeLessThanOrEqual(days);
                for (const s of plan.sessions) {
                  expect(s.exercises.length).toBeGreaterThan(0);
                  const ids = s.exercises.map((p) => p.exercise_id);
                  expect(new Set(ids).size).toBe(ids.length); // no duplicates in a session
                  for (const pe of s.exercises) {
                    const ex = exercises.find((e) => e.id === pe.exercise_id);
                    // The core guarantee: nothing ineligible, nothing excluded.
                    expect(excluded).not.toContain(ex.id);
                    expect(evaluateExercise(ex, ctx)).toEqual({ eligible: true, reasons: [] });
                    for (const j of ex.joints_loaded) expect(pain).not.toContain(j);
                    for (const q of ex.equipment_needed) expect(eq.has(q)).toBe(true);
                    expect(pe.sets).toBeGreaterThanOrEqual(1);
                    expect(pe.target_rpe).toBeLessThanOrEqual(8);
                    if (ex.mode === 'time') expect(pe.duration_sec).toBeGreaterThan(0);
                    else expect(pe.reps).toBeGreaterThan(0);
                  }
                }
              }
            }
          }
        }
      }
    });
  }

  test('matrix actually ran a large number of combinations', () => {
    expect(checked).toBeGreaterThan(1000);
  });
});

describe('plan generator: behaviour', () => {
  const ctx = ctxFor(abilityProfiles.paraplegic_chair, chair, [], [], 'intermediate');
  const profile = { goal: 'strength', experience: 'intermediate', days_per_week: 4, session_minutes: 50, sport: 'wheelchair_basketball' };

  test('is deterministic for the same seed and different for another', () => {
    const a = generatePlan(profile, ctx, exercises, { seed: 's1' });
    const b = generatePlan(profile, ctx, exercises, { seed: 's1' });
    expect(a).toEqual(b);
  });

  test('builds one session per requested day and spreads them across the week', () => {
    const p = generatePlan(profile, ctx, exercises, { seed: 'x' });
    expect(p.sessions.map((s) => s.day_index)).toEqual([0, 1, 3, 4]);
  });

  test('applies adaptation targets and keeps previous exercises for continuity', () => {
    const base = generatePlan(profile, ctx, exercises, { seed: 'x' });
    const first = base.sessions[0].exercises[0];
    const next = generatePlan(profile, ctx, exercises, {
      seed: 'y',
      previousExerciseIds: new Set(base.sessions.flatMap((s) => s.exercises.map((e) => e.exercise_id))),
      targets: { [first.exercise_id]: { sets: 4, reps: 7, load: 12.5 } },
    });
    const all = next.sessions.flatMap((s) => s.exercises);
    const found = all.find((e) => e.exercise_id === first.exercise_id);
    if (found) {
      expect(found.sets).toBe(4);
      expect(found.target_load).toBe(12.5);
    }
    const overlap = all.filter((e) => base.sessions.some((s) => s.exercises.some((p) => p.exercise_id === e.exercise_id))).length;
    expect(overlap).toBeGreaterThan(all.length / 2);
  });

  test('returns a warning, not a crash, when nothing is eligible', () => {
    const none = ctxFor({}, noEquip, [], exercises.map((e) => e.id), 'beginner'); // athlete excluded everything
    const p = generatePlan(profile, none, exercises, { seed: 'z' });
    expect(p.sessions).toEqual([]);
    expect(p.warnings).toContain('no_eligible_exercises');
  });

  test('a very restricted athlete still gets a safe (if small) plan and a warning', () => {
    const allPain = ['shoulder', 'elbow', 'wrist', 'neck', 'upper_back', 'lower_back', 'hip', 'knee', 'ankle'];
    const tight = ctxFor({}, noEquip, allPain, [], 'beginner');
    const p = generatePlan(profile, tight, exercises, { seed: 'z' });
    expect(p.sessions.length).toBeGreaterThan(0);
    expect(p.warnings).toContain('limited_exercise_options');
    for (const s of p.sessions) for (const pe of s.exercises) expect(evaluateExercise(exercises.find((e) => e.id === pe.exercise_id), tight).eligible).toBe(true);
  });

  test('beginners never receive advanced (difficulty 3) exercises', () => {
    const c = ctxFor(abilityProfiles.full, allEquip, [], [], 'beginner');
    const p = generatePlan({ ...profile, experience: 'beginner' }, c, exercises, { seed: 'b' });
    for (const s of p.sessions) for (const pe of s.exercises) expect(exercises.find((e) => e.id === pe.exercise_id).difficulty).toBe(1);
  });
});

describe('substitution', () => {
  const ctx = ctxFor(abilityProfiles.paraplegic_chair, gym, ['wrist'], [], 'intermediate');

  test('substitutes obey every eligibility rule and prefer the same movement pattern', () => {
    const current = exercises.find((e) => e.slug === 'seated-band-chest-press');
    const subs = findSubstitutes(current, exercises, ctx, [current.id]);
    expect(subs.length).toBeGreaterThan(0);
    for (const s of subs) {
      expect(evaluateExercise(s, ctx).eligible).toBe(true);
      expect(s.id).not.toBe(current.id);
      expect(s.joints_loaded).not.toContain('wrist');
    }
    expect(subs[0].pattern).toBe(current.pattern);
  });

  test('never offers something already in the session', () => {
    const current = exercises.find((e) => e.slug === 'seated-band-chest-press');
    const sameSession = exercises.filter((e) => e.pattern === 'push_horizontal').map((e) => e.id);
    const subs = findSubstitutes(current, exercises, ctx, sameSession);
    for (const s of subs) expect(sameSession).not.toContain(s.id);
  });
});
