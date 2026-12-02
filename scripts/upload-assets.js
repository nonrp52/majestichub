'use strict';
// Загружает картинки из папки assets/ в публичный bucket Supabase Storage.
// Нужны SUPABASE_URL и SUPABASE_SERVICE_KEY (service_role) в .env. Ключ в репозиторий не попадает.
const fs = require('node:fs');
const path = require('node:path');
const { loadEnv } = require('../src/env');
loadEnv();
const { SUPABASE_URL, SUPABASE_SERVICE_KEY, SUPABASE_BUCKET = 'images' } = process.env;
if (!SUPABASE_URL || !SUPABASE_SERVICE_KEY) { console.error('Задайте SUPABASE_URL и SUPABASE_SERVICE_KEY в .env'); process.exit(1); }
const types = { '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp' };
const headers = { apikey: SUPABASE_SERVICE_KEY, Authorization: `Bearer ${SUPABASE_SERVICE_KEY}` };
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));

(async () => {
  const mk = await fetch(`${SUPABASE_URL}/storage/v1/bucket`, { method: 'POST', headers: { ...headers, 'Content-Type': 'application/json' }, body: JSON.stringify({ id: SUPABASE_BUCKET, name: SUPABASE_BUCKET, public: true }) });
  if (!mk.ok && mk.status !== 409 && !(await mk.text()).includes('already exists')) console.warn('Bucket:', mk.status);
  const root = path.join(__dirname, '..', 'assets');
  for (const file of walk(root)) {
    const key = path.relative(root, file).split(path.sep).join('/');
    const r = await fetch(`${SUPABASE_URL}/storage/v1/object/${SUPABASE_BUCKET}/${key}`, { method: 'POST', headers: { ...headers, 'Content-Type': types[path.extname(file)] || 'application/octet-stream', 'x-upsert': 'true' }, body: fs.readFileSync(file) });
    console.log(r.ok ? 'OK ' : `ERR ${r.status}`, key);
  }
  console.log(`\nДобавьте в .env: ASSETS_BASE_URL=${SUPABASE_URL}/storage/v1/object/public/${SUPABASE_BUCKET}`);
})().catch((e) => { console.error(e.message); process.exit(1); });
