'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { loadEnv } = require('../src/env');
const { hashPassword } = require('../src/auth');
const { postgresPool } = require('../db/postgres');

const read = (file) => fs.readFileSync(path.join(__dirname, '..', 'supabase', file), 'utf8');
async function setup() {
  loadEnv();
  if (!process.env.DATABASE_URL) throw new Error('Задайте DATABASE_URL');
  if (process.argv.length > 2) throw new Error('Использование: npm run db:setup');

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
        await client.query('COMMIT');
        console.log('Схема majestic_hub уже создана');
        return;
      }
      if (state.legacy) {
        await client.query(read('migrate-public.sql'));
      } else {
        await client.query(read('schema.sql'));
        await client.query(read('seed.sql').replaceAll('{{HASH}}', hashPassword('demo1234')));
        await client.query(read('complete-starter-guides.sql'));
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
