const jwt = require('jsonwebtoken');
const { HttpError, asyncHandler } = require('../utils/helpers');

function signToken(user, config) {
  return jwt.sign({ sub: user.id, role: user.role }, config.jwtSecret, { expiresIn: '14d' });
}

/** Verifies the bearer token AND that the account still exists (deleted accounts lose access instantly). */
function authenticate(pool, config) {
  return asyncHandler(async (req, _res, next) => {
    const header = req.headers.authorization || '';
    const token = header.startsWith('Bearer ') ? header.slice(7) : null;
    if (!token) throw new HttpError(401, 'Please sign in.', 'unauthenticated');
    let payload;
    try {
      payload = jwt.verify(token, config.jwtSecret);
    } catch (_) {
      throw new HttpError(401, 'Your session has expired. Please sign in again.', 'unauthenticated');
    }
    const { rows } = await pool.query('SELECT id, email, role FROM users WHERE id = $1', [payload.sub]);
    if (!rows[0]) throw new HttpError(401, 'Account not found.', 'unauthenticated');
    req.user = rows[0];
    next();
  });
}

const requireRole = (role) => (req, _res, next) =>
  req.user && req.user.role === role ? next() : next(new HttpError(403, `This area is for ${role}s.`, 'forbidden'));

module.exports = { signToken, authenticate, requireRole };
