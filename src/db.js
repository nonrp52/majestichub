'use strict';
const { loadEnv } = require('./env');
loadEnv();
if (!process.env.DATABASE_URL) throw new Error('Задайте DATABASE_URL в .env');

const { types } = require('pg');
const { postgresPool } = require('../db/postgres');
types.setTypeParser(20, (v) => parseInt(v, 10));
types.setTypeParser(1700, (v) => parseFloat(v));
types.setTypeParser(1082, (v) => v);
types.setTypeParser(1114, (v) => v);
types.setTypeParser(1184, (v) => new Date(v).toISOString());
const pool = postgresPool();
const conv = (sql) => { let i = 0; return sql.replace(/\?/g, () => `$${++i}`).replace(/\bLIKE\b/g, 'ILIKE'); };
const make = (exec) => ({
  q: async (sql, ...p) => (await exec(conv(sql), p)).rows,
  one: async (sql, ...p) => (await exec(conv(sql), p)).rows[0],
  run: async (sql, ...p) => ({ changes: (await exec(conv(sql), p)).rowCount }),
  insert: async (sql, ...p) => (await exec(conv(sql) + ' RETURNING id', p)).rows[0].id,
});
module.exports = { kind: 'postgres', ...make((s, p) => pool.query(s, p)), tx: async (fn) => {
  const client = await pool.connect();
  try { await client.query('BEGIN'); const r = await fn(make((s, p) => client.query(s, p))); await client.query('COMMIT'); return r; }
  catch (e) { await client.query('ROLLBACK'); throw e; } finally { client.release(); }
} };
