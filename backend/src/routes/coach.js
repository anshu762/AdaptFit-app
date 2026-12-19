const express = require('express');
const { z } = require('zod');
const { HttpError, asyncHandler } = require('../utils/helpers');
const { requireRole } = require('../middleware/auth');
const { loadAthlete, loadPlan, latestPlanId, loadLogs } = require('../services/store');
const { athleteSummary } = require('../services/summary');

module.exports = ({ pool, config, auth }) => {
  const r = express.Router();
  r.use(auth, requireRole('coach'));
  r.use((_req, _res, next) => (config.flags.coach_view ? next() : next(new HttpError(404, 'Not available', 'disabled'))));

  // Always the same answer, so a coach cannot probe which emails belong to athletes.
  r.post('/link', asyncHandler(async (req, res) => {
    const { athlete_email } = z.object({ athlete_email: z.string().trim().toLowerCase().email() }).parse(req.body);
    const a = await pool.query("SELECT id FROM users WHERE email = $1 AND role = 'athlete'", [athlete_email]);
    if (a.rows[0]) {
      const dup = await pool.query('SELECT 1 FROM coach_links WHERE coach_id = $1 AND athlete_id = $2', [req.user.id, a.rows[0].id]);
      if (!dup.rows[0]) await pool.query("INSERT INTO coach_links (coach_id, athlete_id, status) VALUES ($1,$2,'pending')", [req.user.id, a.rows[0].id]);
    }
    res.status(202).json({ message: 'If that athlete exists, they have been asked to approve your request.' });
  }));

  async function accepted(coachId, athleteId) {
    const q = await pool.query("SELECT 1 FROM coach_links WHERE coach_id = $1 AND athlete_id = $2 AND status = 'accepted'", [coachId, athleteId]);
    if (!q.rows[0]) throw new HttpError(404, 'Athlete not found.', 'not_found');
  }

  r.get('/athletes', asyncHandler(async (req, res) => {
    const links = await pool.query(
      `SELECT l.athlete_id, l.status, u.email FROM coach_links l JOIN users u ON u.id = l.athlete_id WHERE l.coach_id = $1 ORDER BY u.email`,
      [req.user.id]
    );
    const out = [];
    for (const l of links.rows) {
      if (l.status !== 'accepted') {
        out.push({ athlete_id: l.athlete_id, email: l.email, status: l.status });
        continue;
      }
      const [a, s] = await Promise.all([loadAthlete(pool, l.athlete_id), athleteSummary(pool, l.athlete_id, 4)]);
      out.push({
        athlete_id: l.athlete_id, email: l.email, status: l.status,
        sport: a.profile && a.profile.sport, goal: a.profile && a.profile.goal,
        consistency_4w: s.consistency_4w, last_workout: s.last_workout, pain_events_4w: s.pain_events_4w, streak_weeks: s.streak_weeks,
      });
    }
    res.json({ athletes: out });
  }));

  r.get('/athletes/:athleteId', asyncHandler(async (req, res) => {
    const athleteId = Number(req.params.athleteId);
    await accepted(req.user.id, athleteId);
    const u = await pool.query('SELECT id, email FROM users WHERE id = $1', [athleteId]);
    const [a, summary, logs, planId] = await Promise.all([
      loadAthlete(pool, athleteId),
      athleteSummary(pool, athleteId, 8),
      loadLogs(pool, athleteId, { limit: 15 }),
      latestPlanId(pool, athleteId),
    ]);
    res.json({
      athlete: { ...u.rows[0], profile: a.profile, ability: a.ability, equipment: a.equipment },
      summary, recent_workouts: logs, plan: planId ? await loadPlan(pool, planId) : null,
    });
  }));

  r.delete('/athletes/:athleteId', asyncHandler(async (req, res) => {
    await pool.query('DELETE FROM coach_links WHERE coach_id = $1 AND athlete_id = $2', [req.user.id, Number(req.params.athleteId)]);
    res.json({ ok: true });
  }));

  return r;
};
