'use strict';
// Дымовой тест: создаёт временную БД, запускает сервер и проверяет ключевые сценарии.
// Запуск: npm test  (понадобится для GitHub Actions в работе 64-66)
const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { spawn, spawnSync } = require('node:child_process');
const path = require('node:path');
const { once } = require('node:events');
const fs = require('node:fs');
const os = require('node:os');

const root = path.join(__dirname, '..');
const tempDir = fs.mkdtempSync(path.join(os.tmpdir(), 'majestic-test-'));
const dbPath = path.join(tempDir, 'majestic.db');
const env = { ...process.env, DB_PATH: dbPath, DATABASE_URL: process.env.TEST_DATABASE_URL || '', HOST: '127.0.0.1', SITE_URL: 'http://localhost:3999', PORT: '3999', SESSION_SECRET: 'test-secret' };
const flags = ['--disable-warning=ExperimentalWarning'];
const base = 'http://localhost:3999';
let server;

before(async () => {
  const setup = env.DATABASE_URL ? 'scripts/setup-db.js' : 'db/init.js';
  const init = spawnSync('node', [...flags, setup], { cwd: root, env });
  assert.strictEqual(init.status, 0, init.stderr.toString());
  server = spawn('node', [...flags, 'server.js'], { cwd: root, env });
  for (let i = 0; i < 50; i++) {
    try { if ((await fetch(base + '/api/health')).ok) return; } catch { /* сервер ещё запускается */ }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error('Сервер не запустился');
});
after(async () => {
  if (server && server.exitCode === null && server.signalCode === null) {
    const exit = once(server, 'exit');
    server.kill();
    await exit;
  }
  fs.rmSync(tempDir, { recursive: true, force: true });
});

test('API здоровья отвечает ok', async () => {
  const health = await (await fetch(base + '/api/health')).json();
  assert.strictEqual(health.status, 'ok');
  assert.strictEqual(health.db, env.DATABASE_URL ? 'postgres' : 'sqlite');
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

test('страницы в sitemap ссылаются на собственный канонический URL', async () => {
  for (const path of ['/category/1', '/posts/sistema-otdelov', '/catalog/businesses', '/orgs/frakciya-gov']) {
    const response = await fetch(base + path);
    assert.ok(response.ok, path);
    assert.ok((await response.text()).includes(`<link rel="canonical" href="${base + path}">`), path);
  }
});

test('сравнение и общий поиск работают на сохранённых данных', async () => {
  const compared = await fetch(base + '/compare?left=1&right=2');
  assert.match(await compared.text(), /<h2[^>]*>MCL<\/h2>[\s\S]*<h2[^>]*>New York<\/h2>/);
  const found = await fetch(base + '/search?q=New%20York');
  assert.match(await found.text(), /href="\/compare\?left=2">New York/);
});

test('черновик доступен его автору и исключён из публичного поиска', async () => {
  const page = '/guides/new';
  assert.strictEqual((await fetch(base + page, { redirect: 'manual' })).status, 303);
  const login = await fetch(base + '/login', {
    method: 'POST', redirect: 'manual', body: new URLSearchParams({ username: 'tony', password: 'demo1234' }),
  });
  const cookie = login.headers.get('set-cookie').split(';')[0];
  const title = 'Private test ' + process.pid;
  const post = await fetch(base + page, {
    method: 'POST', redirect: 'manual', headers: { Cookie: cookie },
    body: new URLSearchParams({ title, category: '1', body: 'Проверочный черновик с текстом достаточной длины.' }),
  });
  assert.strictEqual(post.status, 303);
  assert.match(await (await fetch(base + page, { headers: { Cookie: cookie } })).text(), new RegExp(title));
  assert.match(await (await fetch(base + '/search?q=' + encodeURIComponent(title))).text(), /Ничего не найдено/);
});
