'use strict';
const crypto = require('node:crypto');

function hashPassword(password) {
  const salt = crypto.randomBytes(16).toString('hex');
  return `${salt}:${crypto.scryptSync(password, salt, 32).toString('hex')}`;
}
function verifyPassword(password, stored) {
  const [salt, hash] = String(stored).split(':');
  if (!salt || !hash) return false;
  const test = crypto.scryptSync(password, salt, 32);
  const real = Buffer.from(hash, 'hex');
  return real.length === test.length && crypto.timingSafeEqual(real, test);
}
const secret = () => process.env.SESSION_SECRET || 'dev-only-secret-change-me';
const sign = (v) => crypto.createHmac('sha256', secret()).update(String(v)).digest('hex');

// Cookie вида "<id>.<подпись HMAC>": подделать без SESSION_SECRET нельзя
function signSession(userId) { return `${userId}.${sign(userId)}`; }
function readSession(value) {
  if (!value) return null;
  const [id, sig] = value.split('.');
  const exp = sign(id);
  if (!sig || sig.length !== exp.length || !crypto.timingSafeEqual(Buffer.from(sig), Buffer.from(exp))) return null;
  return Number(id) || null;
}
module.exports = { hashPassword, verifyPassword, signSession, readSession };
