const { ZodError } = require('zod');
const { HttpError } = require('../utils/helpers');

function notFound(_req, _res, next) {
  next(new HttpError(404, 'Not found', 'not_found'));
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, _req, res, _next) {
  if (err instanceof ZodError) {
    const first = err.issues[0];
    const where = first && first.path.length ? `${first.path.join('.')}: ` : '';
    return res.status(400).json({ error: { code: 'validation', message: `${where}${first ? first.message : 'Invalid input'}`, details: err.issues } });
  }
  if (err instanceof HttpError) {
    return res.status(err.status).json({ error: { code: err.code || 'error', message: err.message } });
  }
  if (err && err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: { code: 'bad_json', message: 'Invalid JSON body.' } });
  }
  console.error(err); // never leak internals to clients
  return res.status(500).json({ error: { code: 'server_error', message: 'Something went wrong on our side. Please try again.' } });
}

module.exports = { notFound, errorHandler };
