const express = require('express');
const bcrypt = require('bcryptjs');
const { z } = require('zod');
const { HttpError, asyncHandler } = require('../utils/helpers');
const { withTx } = require('../db/pool');
const { loadAthlete, loadLogs } = require('../services/store');
const { CONSENT_VERSION } = require('./auth');

module.exports = ({ pool, config, auth }) => {
  const r = express.Router();
  r.use(auth);

  r.get('/', asyncHandler(async (req, res) => {
    const a = await loadAthlete(pool, req.user.id);
    const c = await pool.query('SELECT type, granted, version, created_at FROM consents WHERE user_id = $1 ORDER BY id', [req.user.id]);
    res.json({ user: { ...req.user, onboarding_done: !!a.profile, has_ability_profile: !!a.ability }, consents: c.rows });
  }));

  // Data portability (DPDP: right to access).
  r.get('/export', asyncHandler(async (req, res) => {
    if (!config.flags.data_export) throw new HttpError(404, 'Not available', 'disabled');
    const a = await loadAthlete(pool, req.user.id);
    const logs = await loadLogs(pool, req.user.id, { limit: 5000 });
    const plans = await pool.query('SELECT id, week_start, version, goal, source, created_at FROM plans WHERE user_id = $1 ORDER BY week_start, version', [req.user.id]);
    const consents = await pool.query('SELECT type, granted, version, created_at FROM consents WHERE user_id = $1', [req.user.id]);
    res.json({ exported_at: new Date().toISOString(), user: req.user, profile: a.profile, ability: a.ability, equipment: a.equipment, consents: consents.rows, plans: plans.rows, workout_logs: logs });
  }));

  // Right to erasure: removes the account and everything linked to it.
  r.delete('/', asyncHandler(async (req, res) => {
    const { password } = z.object({ password: z.string().min(1) }).parse(req.body);
    const { rows } = await pool.query('SELECT password_hash FROM users WHERE id = $1', [req.user.id]);
    if (!(await bcrypt.compare(password, rows[0].password_hash))) throw new HttpError(403, 'Password is incorrect.', 'bad_credentials');
    await withTx(pool, async (c) => {
      // Explicit deletes (in dependency order) so erasure never depends on cascade support.
      const id = req.user.id;
      await c.query('DELETE FROM set_logs WHERE workout_log_id IN (SELECT id FROM workout_logs WHERE user_id = $1)', [id]);
      await c.query('DELETE FROM workout_logs WHERE user_id = $1', [id]);
      await c.query('DELETE FROM planned_exercises WHERE session_id IN (SELECT s.id FROM planned_sessions s JOIN plans p ON p.id = s.plan_id WHERE p.user_id = $1)', [id]);
      await c.query('DELETE FROM planned_sessions WHERE plan_id IN (SELECT id FROM plans WHERE user_id = $1)', [id]);
      await c.query('DELETE FROM plans WHERE user_id = $1', [id]);
      await c.query('DELETE FROM user_equipment WHERE user_id = $1', [id]);
      await c.query('DELETE FROM equipment WHERE created_by = $1', [id]);
      await c.query('DELETE FROM coach_links WHERE coach_id = $1 OR athlete_id = $1', [id]);
      await c.query('DELETE FROM consents WHERE user_id = $1', [id]);
      await c.query('DELETE FROM ability_profiles WHERE user_id = $1', [id]);
      await c.query('DELETE FROM athlete_profiles WHERE user_id = $1', [id]);
      await c.query('DELETE FROM users WHERE id = $1', [id]);
    });
    res.json({ message: 'Your account and all associated data have been deleted.' });
  }));

  r.post('/consents', asyncHandler(async (req, res) => {
    const b = z.object({ type: z.enum(['coach_sharing', 'health_data', 'medical_clearance', 'disclaimer']), granted: z.boolean() }).parse(req.body);
    await pool.query('INSERT INTO consents (user_id, type, version, granted) VALUES ($1,$2,$3,$4)', [req.user.id, b.type, CONSENT_VERSION, b.granted]);
    res.status(201).json({ ok: true });
  }));

  // ---- Coach links, seen from the athlete's side.
  r.get('/coach-links', asyncHandler(async (req, res) => {
    const { rows } = await pool.query(
      `SELECT l.id, l.status, l.created_at, u.email AS coach_email FROM coach_links l
       JOIN users u ON u.id = l.coach_id WHERE l.athlete_id = $1 ORDER BY l.id DESC`,
      [req.user.id]
    );
    res.json({ links: rows });
  }));

  r.post('/coach-links/:id/respond', asyncHandler(async (req, res) => {
    const { accept } = z.object({ accept: z.boolean() }).parse(req.body);
    const id = Number(req.params.id);
    const { rows } = await pool.query('SELECT id FROM coach_links WHERE id = $1 AND athlete_id = $2', [id, req.user.id]);
    if (!rows[0]) throw new HttpError(404, 'Request not found.', 'not_found');
    if (accept) {
      await pool.query("UPDATE coach_links SET status = 'accepted' WHERE id = $1", [id]);
      await pool.query('INSERT INTO consents (user_id, type, version, granted) VALUES ($1,$2,$3,$4)', [req.user.id, 'coach_sharing', CONSENT_VERSION, true]);
    } else {
      await pool.query('DELETE FROM coach_links WHERE id = $1', [id]);
    }
    res.json({ ok: true });
  }));

  r.delete('/coach-links/:id', asyncHandler(async (req, res) => {
    await pool.query('DELETE FROM coach_links WHERE id = $1 AND athlete_id = $2', [Number(req.params.id), req.user.id]);
    res.json({ ok: true });
  }));

  return r;
};
