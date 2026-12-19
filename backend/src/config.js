require('dotenv').config();

/** Read config at call time so tests can override env. */
function getConfig() {
  const env = process.env.NODE_ENV || 'development';
  const jwtSecret = process.env.JWT_SECRET || (env === 'production' ? '' : 'dev-secret-change-me');
  if (!jwtSecret) throw new Error('JWT_SECRET is required in production');
  return {
    env,
    port: Number(process.env.PORT) || 4000,
    databaseUrl: process.env.DATABASE_URL || '',
    jwtSecret,
    corsOrigins: (process.env.CORS_ORIGINS || '*').split(',').map((s) => s.trim()),
    rateLimit: env !== 'test',
    // Feature flags: unfinished features stay off until their phase check passes.
    flags: {
      coach_view: true,
      plan_adaptation: true,
      data_export: true,
      custom_equipment: true,
      social_feed: false,
    },
  };
}

module.exports = { getConfig };
