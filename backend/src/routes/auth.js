const express = require('express');
const bcrypt = require('bcryptjs');
const crypto = require('crypto');
const { z } = require('zod');
const { signToken } = require('../middleware/auth');
const { HttpError, asyncHandler } = require('../utils/helpers');
const { withTx } = require('../db/pool');

const CONSENT_VERSION = '2026-12';
const sha = (s) => crypto.createHash('sha256').update(s).digest('hex');

const email = z.string().trim().toLowerCase().email('Enter a valid email address').max(254);
const password = z
  .string()
  .min(8, 'Password must be at least 8 characters')
  .max(128)
  .refine((p) => /[A-Za-z]/.test(p) && /\d/.test(p), 'Password needs at least one letter and one number');

const registerSchema = z
  .object({
    email,
    password,
    role: z.enum(['athlete', 'coach']).default('athlete'),
    consents: z.object({
      disclaimer: z.boolean(),
      medical_clearance: z.boolean().optional(),
      health_data: z.boolean().optional(),
    }),
  })
  .superRefine((v, ctx) => {
    if (!v.consents.disclaimer) ctx.addIssue({ code: 'custom', path: ['consents', 'disclaimer'], message: 'Please accept the safety disclaimer.' });
    if (v.role === 'athlete') {
      if (!v.consents.medical_clearance) ctx.addIssue({ code: 'custom', path: ['consents', 'medical_clearance'], message: 'Please confirm you have medical clearance to exercise.' });
      if (!v.consents.health_data) ctx.addIssue({ code: 'custom', path: ['consents', 'health_data'], message: 'Consent to process health data is needed to personalise training.' });
    }
  });

module.exports = ({ pool, config }) => {
  const r = express.Router();

  r.post('/register', asyncHandler(async (req, res) => {
    const body = registerSchema.parse(req.body);
    const hash = await bcrypt.hash(body.password, 10);
    const user = await withTx(pool, async (c) => {
      const dup = await c.query('SELECT 1 FROM users WHERE email = $1', [body.email]);
      if (dup.rows[0]) throw new HttpError(409, 'An account with this email already exists.', 'email_taken');
      const ins = await c.query('INSERT INTO users (email, password_hash, role) VALUES ($1,$2,$3) RETURNING id, email, role', [body.email, hash, body.role]);
      const u = ins.rows[0];
      const entries = [['disclaimer', body.consents.disclaimer]];
      if (body.role === 'athlete') entries.push(['medical_clearance', true], ['health_data', true]);
      for (const [type, granted] of entries) {
        await c.query('INSERT INTO consents (user_id, type, version, granted) VALUES ($1,$2,$3,$4)', [u.id, type, CONSENT_VERSION, granted]);
      }
      return u;
    });
    res.status(201).json({ token: signToken(user, config), user: { ...user, onboarding_done: false } });
  }));

  r.post('/login', asyncHandler(async (req, res) => {
    const body = z.object({ email, password: z.string().min(1) }).parse(req.body);
    const { rows } = await pool.query('SELECT * FROM users WHERE email = $1', [body.email]);
    const u = rows[0];
    const ok = u && (await bcrypt.compare(body.password, u.password_hash));
    if (!ok) throw new HttpError(401, 'Incorrect email or password.', 'bad_credentials');
    const p = await pool.query('SELECT 1 FROM athlete_profiles WHERE user_id = $1', [u.id]);
    res.json({ token: signToken(u, config), user: { id: u.id, email: u.email, role: u.role, onboarding_done: !!p.rows[0] } });
  }));

  // Always answers 200 so the endpoint cannot be used to discover which emails have accounts.
  r.post('/forgot', asyncHandler(async (req, res) => {
    const { email: addr } = z.object({ email }).parse(req.body);
    const { rows } = await pool.query('SELECT id FROM users WHERE email = $1', [addr]);
    const out = { message: 'If that email has an account, a reset code has been sent.' };
    if (rows[0]) {
      const token = crypto.randomBytes(4).toString('hex'); // 8 hex chars, easy to type
      await pool.query('UPDATE users SET reset_token_hash = $1, reset_expires = $2 WHERE id = $3', [
        sha(token), new Date(Date.now() + 30 * 60 * 1000).toISOString(), rows[0].id,
      ]);
      // TODO(production): send `token` by email through your provider (SES, Resend, ...). Never return it.
      if (config.env !== 'production') out.dev_reset_token = token;
    }
    res.json(out);
  }));

  r.post('/reset', asyncHandler(async (req, res) => {
    const body = z.object({ email, token: z.string().min(4).max(64), password }).parse(req.body);
    const { rows } = await pool.query('SELECT id, reset_token_hash, reset_expires FROM users WHERE email = $1', [body.email]);
    const u = rows[0];
    const valid = u && u.reset_token_hash === sha(body.token.trim().toLowerCase()) && u.reset_expires && new Date(u.reset_expires).getTime() > Date.now();
    if (!valid) throw new HttpError(400, 'That reset code is invalid or has expired.', 'bad_reset');
    const hash = await bcrypt.hash(body.password, 10);
    await pool.query('UPDATE users SET password_hash = $1, reset_token_hash = NULL, reset_expires = NULL WHERE id = $2', [hash, u.id]);
    res.json({ message: 'Password updated. You can sign in now.' });
  }));

  return r;
};
module.exports.CONSENT_VERSION = CONSENT_VERSION;
