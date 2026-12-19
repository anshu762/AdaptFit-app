const { loadLogs, loadExercises } = require('./store');
const { buildSummary } = require('./analytics');

async function plannedSessionsByWeek(db, userId) {
  const { rows } = await db.query(
    `SELECT p.week_start, p.version, COUNT(s.id) AS n FROM plans p
     LEFT JOIN planned_sessions s ON s.plan_id = p.id WHERE p.user_id = $1 GROUP BY p.id, p.week_start, p.version`,
    [userId]
  );
  const best = {};
  for (const r of rows) {
    if (!best[r.week_start] || Number(r.version) > best[r.week_start].version) best[r.week_start] = { version: Number(r.version), n: Number(r.n) };
  }
  return Object.fromEntries(Object.entries(best).map(([k, v]) => [k, v.n]));
}

async function athleteSummary(db, userId, weeks = 8) {
  const [logs, plannedByWeek, exercises] = await Promise.all([
    loadLogs(db, userId, { limit: 2000 }),
    plannedSessionsByWeek(db, userId),
    loadExercises(db),
  ]);
  const names = Object.fromEntries(exercises.map((e) => [e.id, e.name]));
  return buildSummary({ logs, plannedByWeek, names, weeks });
}

module.exports = { athleteSummary, plannedSessionsByWeek };
