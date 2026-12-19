const { getConfig } = require('./config');
const { createPool } = require('./db/pool');
const { createApp } = require('./app');

const config = getConfig();
const pool = createPool(config.databaseUrl);
const app = createApp(pool, config);

const server = app.listen(config.port, () => console.log(`AdaptFit API listening on :${config.port} (${config.env})`));

const shutdown = () => server.close(() => pool.end().then(() => process.exit(0)));
process.on('SIGTERM', shutdown);
process.on('SIGINT', shutdown);
