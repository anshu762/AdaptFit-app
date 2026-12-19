const express = require('express');
const { z } = require('zod');
const { HttpError, asyncHandler } = require('../utils/helpers');
const { loadExercises, buildContext } = require('../services/store');
const { evaluateExercise } = require('../services/eligibility');
const O = require('../data/options');

module.exports = ({ pool, config, auth }) => {
  const r = express.Router();

  // Public: enumerations and feature flags the app uses to build its forms.
  r.get('/meta/options', (_req, res) => {
    res.json({
      sports: O.SPORTS, goals: O.GOALS, experience: O.EXPERIENCE, mobility_types: O.MOBILITY_TYPES,
      abilities: O.ABILITIES, ability_levels: O.ABILITY_LEVELS, pain_areas: O.PAIN_AREAS, body_regions: O.BODY_REGIONS, flags: config.flags,
    });
  });

  r.use(auth);

  // ---- Equipment
  r.get('/equipment', asyncHandler(async (req, res) => {
    const { rows } = await pool.query(
      'SELECT id, slug, name, is_custom, equivalent_slug FROM equipment WHERE is_custom = false OR created_by = $1 ORDER BY is_custom, name',
      [req.user.id]
    );
    res.json({ equipment: rows });
  }));

  r.post('/equipment', asyncHandler(async (req, res) => {
    if (!config.flags.custom_equipment) throw new HttpError(404, 'Not available', 'disabled');
    const b = z.object({ name: z.string().trim().min(2).max(60), works_like: z.string().max(60).nullable().optional() }).parse(req.body);
    let equivalent = null;
    if (b.works_like) {
      const q = await pool.query('SELECT slug FROM equipment WHERE slug = $1 AND is_custom = false', [b.works_like]);
      if (!q.rows[0]) throw new HttpError(400, 'Unknown catalogue item.', 'validation');
      equivalent = q.rows[0].slug;
    }
    const slug = `custom-${req.user.id}-${b.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '')}`.slice(0, 80);
    const dup = await pool.query('SELECT id FROM equipment WHERE slug = $1', [slug]);
    if (dup.rows[0]) throw new HttpError(409, 'You already added that item.', 'duplicate');
    const ins = await pool.query(
      'INSERT INTO equipment (slug, name, is_custom, created_by, equivalent_slug) VALUES ($1,$2,true,$3,$4) RETURNING id, slug, name, is_custom, equivalent_slug',
      [slug, b.name, req.user.id, equivalent]
    );
    res.status(201).json({ equipment: ins.rows[0] });
  }));

  // ---- Exercise library
  r.get('/exercises', asyncHandler(async (req, res) => {
    const q = z.object({
      q: z.string().max(80).optional(),
      sport: z.string().max(40).optional(),
      equipment: z.string().max(60).optional(),
      region: z.string().max(40).optional(),
      pattern: z.string().max(40).optional(),
      eligible: z.enum(['0', '1']).optional(),
      page: z.coerce.number().int().min(1).default(1),
      limit: z.coerce.number().int().min(1).max(100).default(50),
    }).parse(req.query);

    const [all, { ctx }] = await Promise.all([loadExercises(pool), buildContext(pool, req.user.id)]);
    const term = (q.q || '').trim().toLowerCase();
    let list = all.map((e) => ({ ...e, ...evaluateExercise(e, ctx) }));
    if (term) list = list.filter((e) => e.name.toLowerCase().includes(term) || e.pattern.includes(term) || e.body_region.includes(term));
    if (q.sport) list = list.filter((e) => e.sport_tags.includes(q.sport));
    if (q.equipment === 'none') list = list.filter((e) => e.equipment_needed.length === 0);
    else if (q.equipment) list = list.filter((e) => e.equipment_needed.includes(q.equipment));
    if (q.region) list = list.filter((e) => e.body_region === q.region);
    if (q.pattern) list = list.filter((e) => e.pattern === q.pattern);
    if (q.eligible === '1') list = list.filter((e) => e.eligible);

    const total = list.length;
    const start = (q.page - 1) * q.limit;
    res.json({ total, page: q.page, exercises: list.slice(start, start + q.limit) });
  }));

  r.get('/exercises/:id', asyncHandler(async (req, res) => {
    const id = Number(req.params.id);
    const [all, { ctx }] = await Promise.all([loadExercises(pool), buildContext(pool, req.user.id)]);
    const e = all.find((x) => x.id === id);
    if (!e) throw new HttpError(404, 'Exercise not found.', 'not_found');
    res.json({ exercise: { ...e, ...evaluateExercise(e, ctx) } });
  }));

  return r;
};
