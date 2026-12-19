const { getConfig } = require('../config');
const { createPool } = require('./pool');
const { runMigrations } = require('./migrate');
const { seedCatalog } = require('./seed');

async function main() {
  const cmd = process.argv[2];
  const pool = createPool(getConfig().databaseUrl);
  try {
    if (cmd === 'migrate') {
      const applied = await runMigrations(pool);
      console.log(applied.length ? `Applied: ${applied.join(', ')}` : 'Database already up to date.');
    } else if (cmd === 'seed') {
      const r = await seedCatalog(pool);
      console.log(`Seeded equipment (${r.equipment}) and exercises (${r.exercises}).`);
    } else {
      console.log('Usage: node src/db/cli.js <migrate|seed>');
      process.exitCode = 1;
    }
  } finally {
    await pool.end();
  }
}

main().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
