'use strict';
// Дымовой тест: создаёт временную БД, запускает сервер и проверяет ключевые сценарии.
// Запуск: npm test  (понадобится для GitHub Actions в работе 64-66)
const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { spawn, spawnSync } = require('node:child_process');
const path = require('node:path');
const fs = require('node:fs');
const os = require('node:os');

const root = path.join(__dirname, '..');
const dbPath = path.join(os.tmpdir(), `majestic-test-${process.pid}.db`);
const env = { ...process.env, DB_PATH: dbPath, PORT: '3999', SESSION_SECRET: 'test-secret' };
const flags = ['--disable-warning=ExperimentalWarning'];
const base = 'http://localhost:3999';
let server;

before(async () => {
  const init = spawnSync('node', [...flags, 'db/init.js'], { cwd: root, env });
  assert.strictEqual(init.status, 0, init.stderr.toString());
  server = spawn('node', [...flags, 'src/server.js'], { cwd: root, env });
  for (let i = 0; i < 50; i++) {
    try { if ((await fetch(base + '/api/health')).ok) return; } catch { /* сервер ещё запускается */ }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error('Сервер не запустился');
});
after(() => { server?.kill(); fs.rmSync(dbPath, { force: true }); });

test('API здоровья отвечает ok', async () => {
  assert.strictEqual((await (await fetch(base + '/api/health')).json()).status, 'ok');
});
test('данные вики: 72 позиции каталога, 109 статей, 20 серверов', async () => {
  assert.strictEqual((await (await fetch(base + '/api/catalog')).json()).length, 72);
  assert.strictEqual((await (await fetch(base + '/api/guides')).json()).length, 109);
  assert.strictEqual((await (await fetch(base + '/api/servers')).json()).length, 20);
});
test('статья вики «Система отделов» открывается', async () => {
  const r = await fetch(base + '/posts/sistema-otdelov');
  assert.strictEqual(r.status, 200);
  assert.match(await r.text(), /Настройка отделов/);
});
test('калькулятор: 500000 / (60000-15000) = 12 дн., возврат при продаже государству 75 %', async () => {
  const r = await fetch(base + '/calc', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'investment=500000&income=60000&expense=15000' });
  const t = await r.text();
  assert.match(t, /12 дн\./);
  assert.match(t, /\$375 000/);
});
test('убыточный бизнес не окупается', async () => {
  const r = await fetch(base + '/calc', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: 'investment=500000&income=10000&expense=15000' });
  assert.match(await r.text(), /не окупится/);
});
test('страница персонажей требует входа', async () => {
  const r = await fetch(base + '/characters', { redirect: 'manual' });
  assert.strictEqual(r.status, 303);
});
test('подделанная cookie не даёт доступ', async () => {
  const r = await fetch(base + '/characters', { redirect: 'manual', headers: { Cookie: 'sid=1.deadbeef' } });
  assert.strictEqual(r.status, 303);
});

// ---------- SEO (практическая 70–71 и аудит 79–80) ----------
test('robots.txt: закрывает API и закрытые разделы, содержит Sitemap', async () => {
  const r = await fetch(base + '/robots.txt');
  assert.strictEqual(r.status, 200);
  const t = await r.text();
  assert.match(t, /Disallow: \/api\//);
  assert.match(t, /Sitemap: https?:\/\/.+\/sitemap\.xml/);
  // страницы с noindex нельзя закрывать в robots.txt — иначе робот не увидит метатег
  assert.doesNotMatch(t, /Disallow: \/login/);
});
test('sitemap.xml: абсолютные адреса, есть статьи, нет закрытых страниц', async () => {
  const r = await fetch(base + '/sitemap.xml');
  assert.strictEqual(r.status, 200);
  const x = await r.text();
  assert.match(x, /<urlset xmlns="http:\/\/www\.sitemaps\.org\/schemas\/sitemap\/0\.9">/);
  assert.match(x, /<loc>https?:\/\/[^<]+\/posts\/sistema-otdelov<\/loc>/);
  assert.doesNotMatch(x, /\/login|\/leader|\/applications|\/characters|\/api\//);
});
test('у страниц есть description, canonical и уникальный title', async () => {
  const titles = new Set();
  for (const p of ['/', '/guides', '/calc', '/orgs', '/servers', '/jobs']) {
    const h = await (await fetch(base + p)).text();
    assert.match(h, /<meta name="description" content="[^"]{30,}"/, p);
    assert.match(h, /<link rel="canonical" href="https?:\/\//, p);
    assert.match(h, /<h1[ >]/, p);
    titles.add(h.match(/<title>(.*?)<\/title>/)[1]);
  }
  assert.strictEqual(titles.size, 6);
});
test('/login и /register закрыты метатегом noindex', async () => {
  for (const p of ['/login', '/register']) {
    assert.match(await (await fetch(base + p)).text(), /<meta name="robots" content="noindex, nofollow">/, p);
  }
});
test('ответы API содержат X-Robots-Tag: noindex', async () => {
  assert.match((await fetch(base + '/api/health')).headers.get('x-robots-tag'), /noindex/);
});
test('уровни заголовков не пропускаются (h1 → h2 → h3)', async () => {
  for (const p of ['/', '/guides', '/calc', '/orgs/frakciya-gov', '/category/1', '/posts/sistema-otdelov', '/servers']) {
    const r = await fetch(base + p);
    assert.strictEqual(r.status, 200, p);
    const levels = [...(await r.text()).matchAll(/<h([1-6])[ >]/g)].map((m) => +m[1]);
    assert.strictEqual(levels.filter((l) => l === 1).length, 1, `${p}: должен быть один h1`);
    levels.reduce((prev, l) => { assert.ok(l <= prev + 1, `${p}: пропущен уровень h${prev + 1}`); return l; }, 0);
  }
});
