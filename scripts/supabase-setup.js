'use strict';
// Создаёт таблицы в Supabase (PostgreSQL) и загружает данные. Нужен DATABASE_URL в .env (строка подключения из Supabase).
const fs = require('node:fs');
const path = require('node:path');
const { loadEnv } = require('../src/env');
const { hashPassword } = require('../src/auth');
loadEnv();
if (!process.env.DATABASE_URL) { console.error('Задайте DATABASE_URL в .env (Supabase → Project Settings → Database → Connection string)'); process.exit(1); }
const { Pool } = require('pg');
(async () => {
  const pool = new Pool({ connectionString: process.env.DATABASE_URL, ssl: { rejectUnauthorized: false } });
  const read = (f) => fs.readFileSync(path.join(__dirname, '..', 'supabase', f), 'utf8');
  const existing = await pool.query("SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='users'");
  if (existing.rowCount && process.argv[2] !== '--reset') { console.error('Таблицы уже существуют. Для пересоздания запустите: npm run db:supabase -- --reset'); process.exit(1); }
  if (process.argv[2] === '--reset') {
    await pool.query("DROP SCHEMA public CASCADE; CREATE SCHEMA public; GRANT ALL ON SCHEMA public TO postgres, anon, authenticated, service_role;");
  }
  await pool.query(read('schema.sql'));
  await pool.query(read('seed.sql').replaceAll('{{HASH}}', hashPassword('demo1234')));
  const { rows } = await pool.query("SELECT table_name, (xpath('/row/c/text()', query_to_xml('select count(*) as c from ' || table_name, false, true, '')))[1]::text AS n FROM information_schema.tables WHERE table_schema='public' ORDER BY 1");
  rows.forEach((r) => console.log(r.table_name.padEnd(20), r.n));
  console.log('\nГотово. Демо-пароль для всех пользователей: demo1234');
  await pool.end();
})().catch((e) => { console.error(e.message); process.exit(1); });
