const equipment = require('../data/equipment');
const exercises = require('../data/exercises');

/** Idempotent: inserts missing rows, updates existing rows by slug. Never deletes. */
async function seedCatalog(pool) {
  const haveEq = new Set((await pool.query('SELECT slug FROM equipment WHERE is_custom = false')).rows.map((r) => r.slug));
  for (const e of equipment) {
    if (haveEq.has(e.slug)) {
      await pool.query('UPDATE equipment SET name = $1 WHERE slug = $2', [e.name, e.slug]);
    } else {
      await pool.query('INSERT INTO equipment (slug, name, is_custom) VALUES ($1, $2, false)', [e.slug, e.name]);
    }
  }

  const have = new Set((await pool.query('SELECT slug FROM exercises')).rows.map((r) => r.slug));
  for (const x of exercises) {
    const vals = [
      x.name, JSON.stringify(x.sport_tags), JSON.stringify(x.equipment_needed),
      JSON.stringify(x.abilities_required), x.body_region, JSON.stringify(x.joints_loaded),
      x.pattern, x.mode, x.difficulty, x.default_duration_sec, x.instructions, x.slug,
    ];
    if (have.has(x.slug)) {
      // coach_reviewed is intentionally NOT overwritten: sign-off lives in the database.
      await pool.query(
        `UPDATE exercises SET name=$1, sport_tags=$2, equipment_needed=$3, abilities_required=$4, body_region=$5,
         joints_loaded=$6, pattern=$7, mode=$8, difficulty=$9, default_duration_sec=$10, instructions=$11
         WHERE slug=$12`,
        vals
      );
    } else {
      await pool.query(
        `INSERT INTO exercises (name, sport_tags, equipment_needed, abilities_required, body_region, joints_loaded,
         pattern, mode, difficulty, default_duration_sec, instructions, slug)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)`,
        vals
      );
    }
  }
  return { equipment: equipment.length, exercises: exercises.length };
}

module.exports = { seedCatalog };
