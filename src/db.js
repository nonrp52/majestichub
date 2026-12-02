'use strict';
// Слой доступа к данным. Если задан DATABASE_URL — работаем с PostgreSQL (Supabase), иначе — с локальным SQLite.
const fs = require('node:fs');
const path = require('node:path');
const { loadEnv } = require('./env');

loadEnv();
const url = process.env.DATABASE_URL;
let impl;

if (url) {
  let Pool, types;
  try { ({ Pool, types } = require('pg')); } catch { console.error('Для Supabase нужен пакет pg: выполните npm install'); process.exit(1); }
  // Возвращаем числа и даты в том же виде, что и SQLite
  types.setTypeParser(20, (v) => parseInt(v, 10));
  types.setTypeParser(1700, (v) => parseFloat(v));
  types.setTypeParser(1082, (v) => v);
  types.setTypeParser(1114, (v) => v);
  types.setTypeParser(1184, (v) => new Date(v).toISOString());
  const pool = new Pool({ connectionString: url, ssl: { rejectUnauthorized: false }, max: 5 });
  const conv = (sql) => { let i = 0; return sql.replace(/\?/g, () => `$${++i}`).replace(/\bLIKE\b/g, 'ILIKE'); };
  const make = (exec) => ({
    q: async (sql, ...p) => (await exec(conv(sql), p)).rows,
    one: async (sql, ...p) => (await exec(conv(sql), p)).rows[0],
    run: async (sql, ...p) => ({ changes: (await exec(conv(sql), p)).rowCount }),
    insert: async (sql, ...p) => (await exec(conv(sql) + ' RETURNING id', p)).rows[0].id,
  });
  impl = { kind: 'postgres', ...make((s, p) => pool.query(s, p)), tx: async (fn) => {
    const client = await pool.connect();
    try { await client.query('BEGIN'); const r = await fn(make((s, p) => client.query(s, p))); await client.query('COMMIT'); return r; }
    catch (e) { await client.query('ROLLBACK'); throw e; } finally { client.release(); }
  } };
} else {
  const { DatabaseSync } = require('node:sqlite');
  const dbPath = path.resolve(process.env.DB_PATH || 'db/majestic_hub.db');
  if (!fs.existsSync(dbPath)) { console.error('База данных не найдена. Выполните: npm run db:init (или задайте DATABASE_URL для Supabase)'); process.exit(1); }
  const db = new DatabaseSync(dbPath);
  db.exec('PRAGMA foreign_keys = ON');
  // Проверяем, что файл базы создан по актуальной схеме (иначе старая БД даёт «no such table»)
  const hasTable = (n) => !!db.prepare("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?").get(n);
  const missing = ['site_images'].filter((n) => !hasTable(n));
  if (!missing.length && !db.prepare('PRAGMA table_info(servers)').all().some((c) => c.name === 'icon_path')) missing.push('servers.icon_path');
  if (missing.length) {
    console.error(`База данных устарела (нет: ${missing.join(', ')}). Пересоздайте её командой: npm run db:init`);
    process.exit(1);
  }
  const t = {
    q: async (sql, ...p) => db.prepare(sql).all(...p),
    one: async (sql, ...p) => db.prepare(sql).get(...p),
    run: async (sql, ...p) => ({ changes: db.prepare(sql).run(...p).changes }),
    insert: async (sql, ...p) => Number(db.prepare(sql).run(...p).lastInsertRowid),
  };
  impl = { kind: 'sqlite', ...t, tx: async (fn) => { db.exec('BEGIN'); try { const r = await fn(t); db.exec('COMMIT'); return r; } catch (e) { db.exec('ROLLBACK'); throw e; } } };
}
module.exports = impl;