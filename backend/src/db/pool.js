const { Pool } = require('pg');

function createPool(databaseUrl) {
  if (!databaseUrl) throw new Error('DATABASE_URL is not set');
  const needsSsl = /sslmode=require|neon\.tech/.test(databaseUrl);
  return new Pool({
    connectionString: databaseUrl,
    ssl: needsSsl ? { rejectUnauthorized: true } : undefined,
    max: 10,
    idleTimeoutMillis: 30000,
  });
}

/** Run fn inside a transaction using a dedicated client. */
async function withTx(pool, fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    try {
      await client.query('ROLLBACK');
    } catch (_) {
      /* ignore */
    }
    throw err;
  } finally {
    client.release();
  }
}

module.exports = { createPool, withTx };
