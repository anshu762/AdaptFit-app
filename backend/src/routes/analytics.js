const express = require('express');
const { z } = require('zod');
const { asyncHandler } = require('../utils/helpers');
const { athleteSummary } = require('../services/summary');

module.exports = ({ pool, auth }) => {
  const r = express.Router();
  r.use(auth);
  r.get('/summary', asyncHandler(async (req, res) => {
    const { weeks } = z.object({ weeks: z.coerce.number().int().min(2).max(26).default(8) }).parse(req.query);
    res.json(await athleteSummary(pool, req.user.id, weeks));
  }));
  return r;
};
