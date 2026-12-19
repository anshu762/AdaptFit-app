const express = require('express');
const { z } = require('zod');
const { HttpError, asyncHandler } = require('../utils/helpers');
const { withTx } = require('../db/pool');
const { loadAthlete } = require('../services/store');
const O = require('../data/options');

const ids = (list) => list.map((x) => x.id);

const athleteSchema = z.object({
  sport: z.enum(ids(O.SPORTS)),
  goal: z.enum(ids(O.GOALS)),
  experience: z.enum(ids(O.EXPERIENCE)),
  days_per_week: z.number().int().min(1).max(6),
  session_minutes: z.number().int().min(15).max(120),
});

const abilityKeys = ids(O.ABILITIES);
const abilitySchema = z.object({
  mobility_type: z.enum(ids(O.MOBILITY_TYPES)),
  limitations: z.record(z.number().int().min(0).max(3)).refine((o) => Object.keys(o).every((k) => abilityKeys.includes(k)), 'Unknown ability'),
  pain_areas: z.array(z.enum(ids(O.PAIN_AREAS))).max(9),
  excluded_exercise_ids: z.array(z.number().int()).max(200).default([]),
});

module.exports = ({ pool, config, auth }) => {
  const r = express.Router();
  r.use(auth);

  r.get('/', asyncHandler(async (req, res) => {
    const a = await loadAthlete(pool, req.user.id);
    res.json({ athlete: a.profile, ability: a.ability, equipment: a.equipment });
  }));

  r.put('/athlete', asyncHandler(async (req, res) => {
    const b = athleteSchema.parse(req.body);
    await pool.query(
      `INSERT INTO athlete_profiles (user_id, sport, goal, experience, days_per_week, session_minutes) VALUES ($1,$2,$3,$4,$5,$6)
       ON CONFLICT (user_id) DO UPDATE SET sport=$2, goal=$3, experience=$4, days_per_week=$5, session_minutes=$6, updated_at=now()`,
      [req.user.id, b.sport, b.goal, b.experience, b.days_per_week, b.session_minutes]
    );
    res.json({ athlete: b });
  }));

  r.put('/ability', asyncHandler(async (req, res) => {
    const b = abilitySchema.parse(req.body);
    if (b.excluded_exercise_ids.length) {
      const q = await pool.query(`SELECT id FROM exercises WHERE id IN (${b.excluded_exercise_ids.map((_, i) => `$${i + 1}`).join(',')})`, b.excluded_exercise_ids);
      if (q.rows.length !== new Set(b.excluded_exercise_ids).size) throw new HttpError(400, 'One of the excluded exercises does not exist.', 'validation');
    }
    await pool.query(
      `INSERT INTO ability_profiles (user_id, mobility_type, limitations, pain_areas, excluded_exercise_ids) VALUES ($1,$2,$3,$4,$5)
       ON CONFLICT (user_id) DO UPDATE SET mobility_type=$2, limitations=$3, pain_areas=$4, excluded_exercise_ids=$5, updated_at=now()`,
      [req.user.id, b.mobility_type, JSON.stringify(b.limitations), JSON.stringify(b.pain_areas), JSON.stringify([...new Set(b.excluded_exercise_ids)])]
    );
    res.json({ ability: b });
  }));

  r.put('/equipment', asyncHandler(async (req, res) => {
    const { equipment_ids } = z.object({ equipment_ids: z.array(z.number().int()).max(100) }).parse(req.body);
    const unique = [...new Set(equipment_ids)];
    await withTx(pool, async (c) => {
      if (unique.length) {
        const ok = await c.query(
          `SELECT id FROM equipment WHERE id IN (${unique.map((_, i) => `$${i + 2}`).join(',')}) AND (is_custom = false OR created_by = $1)`,
          [req.user.id, ...unique]
        );
        if (ok.rows.length !== unique.length) throw new HttpError(400, 'Unknown equipment selected.', 'validation');
      }
      await c.query('DELETE FROM user_equipment WHERE user_id = $1', [req.user.id]);
      for (const id of unique) await c.query('INSERT INTO user_equipment (user_id, equipment_id) VALUES ($1,$2)', [req.user.id, id]);
    });
    const a = await loadAthlete(pool, req.user.id);
    res.json({ equipment: a.equipment });
  }));

  return r;
};
