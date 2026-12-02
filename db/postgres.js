'use strict';
const fs = require('node:fs');
const { Pool } = require('pg');

function postgresPool() {
  const url = new URL(process.env.DATABASE_URL);
  // node-postgres применяет настройки SSL из URI раньше переданного SSL-объекта.
  if (process.env.DATABASE_CA_FILE && ['sslmode', 'sslcert', 'sslkey', 'sslrootcert'].some((key) => url.searchParams.has(key))) {
    throw new Error('При DATABASE_CA_FILE уберите параметры SSL из DATABASE_URL');
  }
  return new Pool({
    connectionString: url.href,
    options: '-c search_path=majestic_hub',
    ssl: process.env.DATABASE_CA_FILE ? { ca: fs.readFileSync(process.env.DATABASE_CA_FILE, 'utf8') } : undefined,
    connectionTimeoutMillis: 10000,
    max: 5,
  });
}
module.exports = { postgresPool };
