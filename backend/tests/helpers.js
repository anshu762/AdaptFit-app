const { newDb } = require('pg-mem');
const { runMigrations } = require('../src/db/migrate');
const { seedCatalog } = require('../src/db/seed');
const { createApp } = require('../src/app');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-secret';

async function makeApp() {
  const db = newDb();
  const { Pool } = db.adapters.createPg();
  const pool = new Pool();
  await runMigrations(pool);
  await seedCatalog(pool);
  const { getConfig } = require('../src/config');
  return { app: createApp(pool, getConfig()), pool };
}

let counter = 0;
async function registerUser(request, app, role = 'athlete') {
  counter += 1;
  const email = `user${counter}_${role}@example.com`;
  const res = await request(app).post('/api/auth/register').send({
    email, password: 'Passw0rd!', role,
    consents: { disclaimer: true, medical_clearance: role === 'athlete', health_data: role === 'athlete' },
  });
  return { email, token: res.body.token, id: res.body.user && res.body.user.id, res };
}

const authed = (request, app, token) => ({
  get: (u) => request(app).get(u).set('Authorization', `Bearer ${token}`),
  post: (u, b) => request(app).post(u).set('Authorization', `Bearer ${token}`).send(b || {}),
  put: (u, b) => request(app).put(u).set('Authorization', `Bearer ${token}`).send(b || {}),
  del: (u, b) => request(app).delete(u).set('Authorization', `Bearer ${token}`).send(b || {}),
});

module.exports = { makeApp, registerUser, authed };
