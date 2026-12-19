const request = require('supertest');
const { makeApp, registerUser, authed } = require('./helpers');
const { weekStartOf, todayISO } = require('../src/utils/helpers');

let app, pool;
beforeAll(async () => {
  ({ app, pool } = await makeApp());
});

const ATHLETE = { sport: 'wheelchair_basketball', goal: 'strength', experience: 'intermediate', days_per_week: 3, session_minutes: 45 };
const ABILITY = {
  mobility_type: 'wheelchair_user',
  limitations: { upper_push: 3, upper_pull: 3, grip: 3, overhead: 3, trunk: 2, lower_body: 0, balance: 0 },
  pain_areas: ['wrist'],
  excluded_exercise_ids: [],
};

async function onboardedAthlete() {
  const u = await registerUser(request, app);
  const api = authed(request, app, u.token);
  const eq = (await api.get('/api/equipment')).body.equipment;
  const pick = ['resistance_bands', 'dumbbells', 'bench', 'medicine_ball', 'cable_machine'].map((s) => eq.find((e) => e.slug === s).id);
  expect((await api.put('/api/profile/athlete', ATHLETE)).status).toBe(200);
  expect((await api.put('/api/profile/ability', ABILITY)).status).toBe(200);
  expect((await api.put('/api/profile/equipment', { equipment_ids: pick })).status).toBe(200);
  return { ...u, api };
}

describe('Phase 1: accounts', () => {
  test('health check and public options', async () => {
    expect((await request(app).get('/health')).body.status).toBe('ok');
    const o = await request(app).get('/api/meta/options');
    expect(o.status).toBe(200);
    expect(o.body.goals.length).toBeGreaterThan(3);
    expect(o.body.flags.social_feed).toBe(false);
  });

  test('register -> login -> me -> forgot/reset', async () => {
    const u = await registerUser(request, app);
    expect(u.res.status).toBe(201);
    expect(u.token).toBeTruthy();

    const login = await request(app).post('/api/auth/login').send({ email: u.email, password: 'Passw0rd!' });
    expect(login.status).toBe(200);
    expect(login.body.user.onboarding_done).toBe(false);

    const me = await authed(request, app, login.body.token).get('/api/me');
    expect(me.body.user.email).toBe(u.email);
    expect(me.body.consents.map((c) => c.type).sort()).toEqual(['disclaimer', 'health_data', 'medical_clearance']);

    const f = await request(app).post('/api/auth/forgot').send({ email: u.email });
    expect(f.body.dev_reset_token).toBeTruthy();
    const bad = await request(app).post('/api/auth/reset').send({ email: u.email, token: 'zzzzzzzz', password: 'NewPass123' });
    expect(bad.status).toBe(400);
    const ok = await request(app).post('/api/auth/reset').send({ email: u.email, token: f.body.dev_reset_token, password: 'NewPass123' });
    expect(ok.status).toBe(200);
    expect((await request(app).post('/api/auth/login').send({ email: u.email, password: 'Passw0rd!' })).status).toBe(401);
    expect((await request(app).post('/api/auth/login').send({ email: u.email, password: 'NewPass123' })).status).toBe(200);
    // code is single-use
    expect((await request(app).post('/api/auth/reset').send({ email: u.email, token: f.body.dev_reset_token, password: 'Another123' })).status).toBe(400);
  });

  test('forgot never reveals whether an email exists', async () => {
    const r = await request(app).post('/api/auth/forgot').send({ email: 'nobody@example.com' });
    expect(r.status).toBe(200);
    expect(r.body.dev_reset_token).toBeUndefined();
  });

  test('registration needs the disclaimer, medical clearance and health-data consent', async () => {
    const base = { email: 'consent@example.com', password: 'Passw0rd!', role: 'athlete' };
    for (const consents of [
      { disclaimer: false, medical_clearance: true, health_data: true },
      { disclaimer: true, medical_clearance: false, health_data: true },
      { disclaimer: true, medical_clearance: true, health_data: false },
    ]) {
      const r = await request(app).post('/api/auth/register').send({ ...base, consents });
      expect(r.status).toBe(400);
    }
  });

  test('validation, duplicates and bad credentials', async () => {
    const u = await registerUser(request, app);
    const dup = await request(app).post('/api/auth/register').send({ email: u.email, password: 'Passw0rd!', consents: { disclaimer: true, medical_clearance: true, health_data: true } });
    expect(dup.status).toBe(409);
    const weak = await request(app).post('/api/auth/register').send({ email: 'weak@example.com', password: 'short', consents: { disclaimer: true, medical_clearance: true, health_data: true } });
    expect(weak.status).toBe(400);
    expect((await request(app).post('/api/auth/login').send({ email: u.email, password: 'wrong-pass1' })).status).toBe(401);
    expect((await request(app).get('/api/me')).status).toBe(401);
    expect((await request(app).get('/api/me').set('Authorization', 'Bearer junk')).status).toBe(401);
  });
});

describe('Phase 2: profile saves and reloads', () => {
  test('athlete, ability and equipment round-trip', async () => {
    const a = await onboardedAthlete();
    const p = (await a.api.get('/api/profile')).body;
    expect(p.athlete).toEqual(ATHLETE);
    expect(p.ability.mobility_type).toBe('wheelchair_user');
    expect(p.ability.limitations.trunk).toBe(2);
    expect(p.ability.pain_areas).toEqual(['wrist']);
    expect(p.equipment.map((e) => e.slug).sort()).toEqual(['bench', 'cable_machine', 'dumbbells', 'medicine_ball', 'resistance_bands']);

    // edit: change goal and pain areas, reload again
    await a.api.put('/api/profile/athlete', { ...ATHLETE, goal: 'endurance', days_per_week: 4 });
    await a.api.put('/api/profile/ability', { ...ABILITY, pain_areas: ['shoulder', 'wrist'] });
    const p2 = (await a.api.get('/api/profile')).body;
    expect(p2.athlete.goal).toBe('endurance');
    expect(p2.athlete.days_per_week).toBe(4);
    expect(p2.ability.pain_areas).toEqual(['shoulder', 'wrist']);
    expect((await authed(request, app, a.token).get('/api/me')).body.user.onboarding_done).toBe(true);
  });

  test('rejects invalid profile input', async () => {
    const u = await registerUser(request, app);
    const api = authed(request, app, u.token);
    expect((await api.put('/api/profile/athlete', { ...ATHLETE, days_per_week: 9 })).status).toBe(400);
    expect((await api.put('/api/profile/athlete', { ...ATHLETE, goal: 'fly' })).status).toBe(400);
    expect((await api.put('/api/profile/ability', { ...ABILITY, limitations: { upper_push: 7 } })).status).toBe(400);
    expect((await api.put('/api/profile/ability', { ...ABILITY, excluded_exercise_ids: [999999] })).status).toBe(400);
  });

  test('custom equipment is private to its owner and can map to a catalogue item', async () => {
    const a = await registerUser(request, app);
    const b = await registerUser(request, app);
    const A = authed(request, app, a.token);
    const B = authed(request, app, b.token);
    const created = await A.post('/api/equipment', { name: 'My resistance tube', works_like: 'resistance_bands' });
    expect(created.status).toBe(201);
    expect((await A.get('/api/equipment')).body.equipment.some((e) => e.is_custom)).toBe(true);
    expect((await B.get('/api/equipment')).body.equipment.some((e) => e.is_custom)).toBe(false);
    expect((await B.put('/api/profile/equipment', { equipment_ids: [created.body.equipment.id] })).status).toBe(400);
    expect((await A.post('/api/equipment', { name: 'My resistance tube' })).status).toBe(409);
  });
});

describe('Phase 3: exercise library', () => {
  test('search, filter and eligibility only return valid exercises', async () => {
    const a = await onboardedAthlete();
    const all = (await a.api.get('/api/exercises?limit=100')).body;
    expect(all.total).toBeGreaterThanOrEqual(40);

    const eligible = (await a.api.get('/api/exercises?eligible=1&limit=100')).body.exercises;
    expect(eligible.length).toBeGreaterThan(5);
    for (const e of eligible) {
      expect(e.eligible).toBe(true);
      expect(e.joints_loaded).not.toContain('wrist'); // pain area
      for (const q of e.equipment_needed) expect(['resistance_bands', 'dumbbells', 'bench', 'medicine_ball', 'cable_machine']).toContain(q);
      expect(e.abilities_required.lower_body || 0).toBe(0); // wheelchair user, lower_body 0
    }
    const barbell = all.exercises.find((e) => e.slug === 'barbell-bench-press');
    expect(barbell.eligible).toBe(false);
    expect(barbell.reasons.length).toBeGreaterThan(0);

    const search = (await a.api.get('/api/exercises?q=row')).body.exercises;
    expect(search.length).toBeGreaterThan(0);
    for (const e of search) expect(`${e.name} ${e.pattern} ${e.body_region}`.toLowerCase()).toContain('row');
    const bands = (await a.api.get('/api/exercises?equipment=resistance_bands')).body.exercises;
    for (const e of bands) expect(e.equipment_needed).toContain('resistance_bands');
    const bodyweight = (await a.api.get('/api/exercises?equipment=none&limit=100')).body.exercises;
    for (const e of bodyweight) expect(e.equipment_needed).toEqual([]);
    const region = (await a.api.get('/api/exercises?region=chest')).body.exercises;
    for (const e of region) expect(e.body_region).toBe('chest');
    const detail = await a.api.get(`/api/exercises/${eligible[0].id}`);
    expect(detail.body.exercise.instructions.length).toBeGreaterThan(10);
    expect((await a.api.get('/api/exercises/999999')).status).toBe(404);
  });

  test('excluded exercises become ineligible', async () => {
    const a = await onboardedAthlete();
    const first = (await a.api.get('/api/exercises?eligible=1')).body.exercises[0];
    await a.api.put('/api/profile/ability', { ...ABILITY, excluded_exercise_ids: [first.id] });
    const after = (await a.api.get(`/api/exercises/${first.id}`)).body.exercise;
    expect(after.eligible).toBe(false);
    expect(after.reasons[0].code).toBe('excluded_by_you');
  });
});

describe('Phase 4: plan generator', () => {
  test('needs a finished profile', async () => {
    const u = await registerUser(request, app);
    expect((await authed(request, app, u.token).post('/api/plans/generate')).status).toBe(409);
  });

  test('generates a safe plan, regenerates as a new version and keeps the old one', async () => {
    const a = await onboardedAthlete();
    const r1 = await a.api.post('/api/plans/generate');
    expect(r1.status).toBe(201);
    const p1 = r1.body.plan;
    expect(p1.version).toBe(1);
    expect(p1.sessions.length).toBe(3);
    expect(p1.generator_version).toBe('1.0.0');
    const eligibleIds = new Set((await a.api.get('/api/exercises?eligible=1&limit=100')).body.exercises.map((e) => e.id));
    for (const s of p1.sessions) for (const e of s.exercises) expect(eligibleIds.has(e.exercise_id)).toBe(true);

    const r2 = await a.api.post('/api/plans/generate');
    expect(r2.body.plan.version).toBe(2);
    expect(r2.body.plan.source).toBe('regenerated');
    const old = await a.api.get(`/api/plans/${p1.id}`);
    expect(old.body.plan).toEqual(p1); // never overwritten
    expect((await a.api.get('/api/plans')).body.plans.length).toBe(2);
    expect((await a.api.get('/api/plans/current')).body.plan.id).toBe(r2.body.plan.id);
  });

  test('plans are private to their owner', async () => {
    const a = await onboardedAthlete();
    const b = await registerUser(request, app);
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    expect((await authed(request, app, b.token).get(`/api/plans/${plan.id}`)).status).toBe(404);
    const pe = plan.sessions[0].exercises[0];
    expect((await authed(request, app, b.token).post(`/api/plans/${plan.id}/exercises/${pe.id}/substitute`)).status).toBe(404);
  });

  test('substitution stays inside the safety rules and never repeats an exercise', async () => {
    const a = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    const session = plan.sessions[0];
    const pe = session.exercises[0];
    const alts = (await a.api.get(`/api/plans/${plan.id}/exercises/${pe.id}/alternatives`)).body.alternatives;
    const eligibleIds = new Set((await a.api.get('/api/exercises?eligible=1&limit=100')).body.exercises.map((e) => e.id));
    for (const x of alts) {
      expect(eligibleIds.has(x.id)).toBe(true);
      expect(session.exercises.map((e) => e.exercise_id)).not.toContain(x.id);
    }
    if (alts.length) {
      const r = await a.api.post(`/api/plans/${plan.id}/exercises/${pe.id}/substitute`, { exercise_id: alts[0].id });
      expect(r.status).toBe(200);
      const updated = r.body.plan.sessions.find((s) => s.id === session.id).exercises.find((e) => e.id === pe.id);
      expect(updated.exercise_id).toBe(alts[0].id);
      expect(updated.substituted_from).toBe(pe.exercise_id);
    }
    const barbell = (await a.api.get('/api/exercises?q=barbell')).body.exercises[0];
    expect((await a.api.post(`/api/plans/${plan.id}/exercises/${pe.id}/substitute`, { exercise_id: barbell.id })).status).toBe(409);
  });
});

describe('Phase 5, 6: logging, adaptation, analytics', () => {
  function logFor(plan, sessionIdx, { rpe, pain = false, loadFor = () => 10, date }) {
    const s = plan.sessions[sessionIdx];
    const sets = [];
    for (const e of s.exercises) {
      for (let n = 1; n <= e.sets; n++) {
        sets.push({ exercise_id: e.exercise_id, planned_exercise_id: e.id, set_number: n, reps: e.reps, load: e.mode === 'time' ? null : loadFor(e), duration_sec: e.duration_sec });
      }
    }
    return { session_id: s.id, date, rpe, pain_flag: pain, notes: 'felt ok', duration_min: 40, sets };
  }

  test('logs persist and history is accurate', async () => {
    const a = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    const body = logFor(plan, 0, { rpe: 6, date: todayISO() });
    const res = await a.api.post('/api/workouts', body);
    expect(res.status).toBe(201);
    expect(res.body.advice).toBeNull();
    const hist = (await a.api.get('/api/workouts')).body.workouts;
    expect(hist).toHaveLength(1);
    expect(hist[0].sets).toHaveLength(body.sets.length);
    expect(hist[0].rpe).toBe(6);
    expect(hist[0].sets[0].exercise_name).toBeTruthy();
    expect((await a.api.get(`/api/workouts/${hist[0].id}`)).body.workout.notes).toBe('felt ok');
  });

  test('validation: rpe range, empty sets, future dates, foreign sessions', async () => {
    const a = await onboardedAthlete();
    const b = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    const good = logFor(plan, 0, { rpe: 6, date: todayISO() });
    expect((await a.api.post('/api/workouts', { ...good, rpe: 11 })).status).toBe(400);
    expect((await a.api.post('/api/workouts', { ...good, sets: [] })).status).toBe(400);
    expect((await a.api.post('/api/workouts', { ...good, date: '2099-01-01' })).status).toBe(400);
    expect((await b.api.post('/api/workouts', good)).status).toBe(404); // someone else's session
    expect((await a.api.post('/api/workouts', { ...good, sets: [{ exercise_id: 999999, set_number: 1, reps: 5 }] })).status).toBe(400);
  });

  test('pain flag returns safety advice and blocks progression next week', async () => {
    const a = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    // Very easy sessions, but with a pain flag on one.
    for (let i = 0; i < plan.sessions.length; i++) {
      const res = await a.api.post('/api/workouts', logFor(plan, i, { rpe: 3, pain: i === 0, date: todayISO(), loadFor: () => 10 }));
      expect(res.status).toBe(201);
      if (i === 0) expect(res.body.advice).toMatch(/physiotherapist|doctor|coach/i);
    }
    const next = await a.api.post('/api/plans/adapt');
    expect(next.status).toBe(201);
    expect(next.body.plan.source).toBe('adapted');
    expect(next.body.plan.adaptation.mode).toBe('hold_pain');
    expect(next.body.plan.adaptation.needs_professional).toBe(true);
    for (const s of next.body.plan.sessions) for (const e of s.exercises) if (e.target_load != null) expect(e.target_load).toBeLessThanOrEqual(10);
  });

  test('easy, complete week -> next week is a new, versioned, progressed plan; the old plan is untouched', async () => {
    const a = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    expect((await a.api.post('/api/plans/adapt')).status).toBe(409); // nothing logged yet
    for (let i = 0; i < plan.sessions.length; i++) {
      await a.api.post('/api/workouts', logFor(plan, i, { rpe: 4, date: todayISO(), loadFor: () => 20 }));
    }
    const next = await a.api.post('/api/plans/adapt');
    expect(next.status).toBe(201);
    const np = next.body.plan;
    expect(np.adaptation.mode).toBe('progress');
    expect(np.week_start).not.toBe(plan.week_start);
    expect(new Date(np.week_start) - new Date(plan.week_start)).toBe(7 * 86400000);
    const loaded = np.sessions.flatMap((s) => s.exercises).filter((e) => e.target_load != null);
    expect(loaded.length).toBeGreaterThan(0);
    for (const e of loaded) expect(e.target_load).toBe(21); // 20 kg + 5%
    // old plan still identical
    expect((await a.api.get(`/api/plans/${plan.id}`)).body.plan).toEqual(plan);
    expect((await a.api.get('/api/plans/current')).body.plan.id).toBe(np.id);
    // personal best detection
    const again = logFor(np, 0, { rpe: 6, date: todayISO(), loadFor: () => 25 });
    const pb = await a.api.post('/api/workouts', again);
    expect(pb.body.personal_bests.length).toBeGreaterThan(0);
  });

  test('analytics summary reflects logged workouts', async () => {
    const a = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    await a.api.post('/api/workouts', logFor(plan, 0, { rpe: 7, date: todayISO(), loadFor: () => 15 }));
    const s = (await a.api.get('/api/analytics/summary?weeks=4')).body;
    expect(s.weekly).toHaveLength(4);
    const cur = s.weekly.find((w) => w.week_start === weekStartOf(todayISO()));
    expect(cur.sessions).toBe(1);
    expect(cur.planned_sessions).toBe(3);
    expect(cur.total_sets).toBeGreaterThan(0);
    expect(cur.avg_rpe).toBe(7);
    expect(s.total_workouts).toBe(1);
    expect(s.personal_bests.length).toBeGreaterThan(0);
    expect(s.streak_weeks).toBe(1);
  });

  test('deleting a workout removes it and its sets', async () => {
    const a = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    const w = (await a.api.post('/api/workouts', logFor(plan, 0, { rpe: 6, date: todayISO() }))).body.workout;
    expect((await a.api.del(`/api/workouts/${w.id}`)).status).toBe(200);
    expect((await a.api.get('/api/workouts')).body.workouts).toHaveLength(0);
    expect(Number((await pool.query('SELECT COUNT(*) AS n FROM set_logs WHERE workout_log_id = $1', [w.id])).rows[0].n)).toBe(0);
  });
});

describe('Coach view', () => {
  test('athlete must approve; coach then sees data; access can be revoked', async () => {
    const a = await onboardedAthlete();
    const c = await registerUser(request, app, 'coach');
    const coach = authed(request, app, c.token);
    expect((await a.api.get('/api/coach/athletes')).status).toBe(403); // athletes cannot use coach routes
    expect((await coach.post('/api/coach/link', { athlete_email: a.email })).status).toBe(202);
    expect((await coach.post('/api/coach/link', { athlete_email: 'ghost@example.com' })).status).toBe(202); // no enumeration

    const pending = (await coach.get('/api/coach/athletes')).body.athletes;
    expect(pending[0].status).toBe('pending');
    expect((await coach.get(`/api/coach/athletes/${pending[0].athlete_id}`)).status).toBe(404); // no access before consent

    const links = (await a.api.get('/api/me/coach-links')).body.links;
    expect(links).toHaveLength(1);
    expect((await a.api.post(`/api/me/coach-links/${links[0].id}/respond`, { accept: true })).status).toBe(200);

    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    await a.api.post('/api/workouts', {
      session_id: plan.sessions[0].id, date: todayISO(), rpe: 7, pain_flag: true,
      sets: [{ exercise_id: plan.sessions[0].exercises[0].exercise_id, set_number: 1, reps: 8, load: 10 }],
    });
    const list = (await coach.get('/api/coach/athletes')).body.athletes;
    expect(list[0].status).toBe('accepted');
    expect(list[0].pain_events_4w).toBe(1);
    const detail = (await coach.get(`/api/coach/athletes/${list[0].athlete_id}`)).body;
    expect(detail.athlete.profile.goal).toBe('strength');
    expect(detail.plan.id).toBe(plan.id);
    expect(detail.recent_workouts).toHaveLength(1);

    // another coach has no access
    const c2 = await registerUser(request, app, 'coach');
    expect((await authed(request, app, c2.token).get(`/api/coach/athletes/${list[0].athlete_id}`)).status).toBe(404);

    // athlete revokes
    await a.api.del(`/api/me/coach-links/${links[0].id}`);
    expect((await coach.get(`/api/coach/athletes/${list[0].athlete_id}`)).status).toBe(404);
  });
});

describe('Privacy', () => {
  test('export contains the athlete data; deletion erases everything and ends access', async () => {
    const a = await onboardedAthlete();
    const plan = (await a.api.post('/api/plans/generate')).body.plan;
    await a.api.post('/api/workouts', { session_id: plan.sessions[0].id, rpe: 6, sets: [{ exercise_id: plan.sessions[0].exercises[0].exercise_id, set_number: 1, reps: 8, load: 10 }] });
    await a.api.post('/api/equipment', { name: 'Home gadget' });

    const exp = (await a.api.get('/api/me/export')).body;
    expect(exp.profile.sport).toBe('wheelchair_basketball');
    expect(exp.workout_logs).toHaveLength(1);
    expect(exp.consents.length).toBeGreaterThanOrEqual(3);

    expect((await a.api.del('/api/me', { password: 'wrong-pass1' })).status).toBe(403);
    expect((await a.api.del('/api/me', { password: 'Passw0rd!' })).status).toBe(200);
    expect((await a.api.get('/api/me')).status).toBe(401);
    for (const t of ['workout_logs', 'plans', 'athlete_profiles', 'ability_profiles', 'user_equipment', 'consents']) {
      const r = await pool.query(`SELECT COUNT(*) AS n FROM ${t} WHERE user_id = $1`, [a.id]);
      expect(Number(r.rows[0].n)).toBe(0);
    }
    expect(Number((await pool.query('SELECT COUNT(*) AS n FROM equipment WHERE created_by = $1', [a.id])).rows[0].n)).toBe(0);
    expect((await request(app).post('/api/auth/login').send({ email: a.email, password: 'Passw0rd!' })).status).toBe(401);
  });
});

describe('Migrations', () => {
  test('are idempotent', async () => {
    const { runMigrations } = require('../src/db/migrate');
    expect(await runMigrations(pool)).toEqual([]);
  });
});
