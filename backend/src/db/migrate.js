const fs = require('fs');
const path = require('path');

/**
 * Applies every migrations/*.sql file exactly once, in filename order.
 * Schema changes are NEVER made by hand: add a new numbered file instead.
 */
async function runMigrations(pool, dir = path.join(__dirname, '..', '..', 'migrations')) {
  try {
    await pool.query('SELECT 1 FROM schema_migrations LIMIT 1');
  } catch (_) {
    await pool.query('CREATE TABLE schema_migrations (name TEXT PRIMARY KEY, applied_at TIMESTAMPTZ NOT NULL DEFAULT now())');
  }
  const done = new Set((await pool.query('SELECT name FROM schema_migrations')).rows.map((r) => r.name));
  const files = fs.readdirSync(dir).filter((f) => f.endsWith('.sql')).sort();
  const applied = [];
  for (const file of files) {
    if (done.has(file)) continue;
    const sql = fs.readFileSync(path.join(dir, file), 'utf8');
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      await client.query(sql);
      await client.query('INSERT INTO schema_migrations (name) VALUES ($1)', [file]);
      await client.query('COMMIT');
      applied.push(file);
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw new Error(`Migration ${file} failed: ${err.message}`);
    } finally {
      client.release();
    }
  }
  return applied;
}

module.exports = { runMigrations };
