const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const compression = require('compression');
const rateLimit = require('express-rate-limit');
const { getConfig } = require('./config');
const { authenticate } = require('./middleware/auth');
const { notFound, errorHandler } = require('./middleware/errors');

function createApp(pool, config = getConfig()) {
  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', 1);
  app.use(helmet());
  app.use(compression());
  app.use(cors({ origin: config.corsOrigins.includes('*') ? true : config.corsOrigins }));
  app.use(express.json({ limit: '200kb' }));

  const auth = authenticate(pool, config);
  const deps = { pool, config, auth };

  app.get('/health', (_req, res) => res.json({ status: 'ok' }));

  if (config.rateLimit) {
    app.use('/api/auth', rateLimit({ windowMs: 15 * 60 * 1000, limit: 40, standardHeaders: true, legacyHeaders: false, message: { error: { code: 'rate_limited', message: 'Too many attempts. Please wait a few minutes.' } } }));
    app.use('/api', rateLimit({ windowMs: 60 * 1000, limit: 300, standardHeaders: true, legacyHeaders: false }));
  }

  app.use('/api/auth', require('./routes/auth')(deps));
  app.use('/api/me', require('./routes/me')(deps));
  app.use('/api/profile', require('./routes/profile')(deps));
  app.use('/api', require('./routes/catalog')(deps));
  app.use('/api/plans', require('./routes/plans')(deps));
  app.use('/api/workouts', require('./routes/workouts')(deps));
  app.use('/api/analytics', require('./routes/analytics')(deps));
  app.use('/api/coach', require('./routes/coach')(deps));

  app.use(notFound);
  app.use(errorHandler);
  return app;
}

module.exports = { createApp };
