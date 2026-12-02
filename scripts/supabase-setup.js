'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { loadEnv } = require('../src/env');
const { hashPassword } = require('../src/auth');
const { postgresPool } = require('../db/postgres');

const read = (file) => fs.readFileSync(path.join(__dirname, '..', 'supabase', file), 'utf8');
const ident = (name) => '"' + name.replaceAll('"', '""') + '"';

async function importSqlite(client, file) {
  const { DatabaseSync } = require('node:sqlite');
  const source = new DatabaseSync(file, { readOnly: true });
  try {
    source.exec('BEGIN');
    const tables = [...read('schema.sql').matchAll(/^CREATE TABLE (\w+)/gm)].map((match) => match[1]);
    for (const table of tables) {
      const cursor = source.prepare('SELECT * FROM ' + ident(table));
      const names = cursor.columns().map((column) => column.name);
      const columns = names.map(ident).join(', ');
      const params = names.map((_, index) => '$' + (index + 1)).join(', ');
      for (const row of cursor.iterate()) {
        await client.query('INSERT INTO ' + ident(table) + ' (' + columns + ') VALUES (' + params + ')',
          names.map((name) => row[name]));
      }
      if (names.includes('id')) {
        await client.query('SELECT setval(pg_get_serial_sequence($1, $2), COALESCE(max(id), 1), max(id) IS NOT NULL) FROM ' + ident(table),
          ['majestic_hub.' + table, 'id']);
      }
    }
  } finally {
    source.close();
  }
}

async function setup() {
  loadEnv();
  if (!process.env.DATABASE_URL) throw new Error('Задайте DATABASE_URL');
  const args = process.argv.slice(2);
  if (args.length && !(args.length === 2 && args[0] === '--from-sqlite')) {
    throw new Error('Использование: npm run db:supabase [-- --from-sqlite путь-к-файлу]');
  }

  const pool = postgresPool();
  try {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      await client.query("SELECT pg_advisory_xact_lock(hashtext('majestic_hub:setup'))");
      const { rows: [state] } = await client.query(
        "SELECT to_regclass('majestic_hub.users') IS NOT NULL AS ready, to_regclass('public.users') IS NOT NULL AND to_regclass('public.site_images') IS NOT NULL AS legacy"
      );
      if (state.ready) {
        if (args.length) throw new Error('Целевая схема уже заполнена. Для импорта укажите пустую базу');
        await client.query('COMMIT');
        console.log('Схема majestic_hub уже создана');
        return;
      }
      if (state.legacy && !args.length) {
        await client.query(read('migrate-public.sql'));
      } else {
        await client.query(read('schema.sql'));
        if (args.length) {
          await client.query("SET LOCAL TIME ZONE 'UTC'");
          await importSqlite(client, path.resolve(args[1]));
        } else {
          await client.query(read('seed.sql').replaceAll('{{HASH}}', hashPassword('demo1234')));
        }
      }
      await client.query('COMMIT');
      console.log('Схема majestic_hub готова');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  } finally {
    await pool.end();
  }
}

setup().catch((error) => { console.error(error.message); process.exitCode = 1; });
