'use strict';
const http = require('node:http');
const { randomUUID } = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const D = require('./src/db');
const { verifyPassword, hashPassword, signSession, readSession } = require('./src/auth');
const V = require('./src/views');
const { esc, money, num, dateRu, plural, asset, C, icon, CATALOGS, layout, statusRu, kindRu } = V;

const PORT = Number(process.env.PORT) || 3000;
const HOST = process.env.HOST || '127.0.0.1';
const PER_PAGE = 10;
const PRIVATE_PATHS = new Set(['/applications', '/characters', '/leader', '/guides/new']);
const SECURE_COOKIE = V.SITE_URL().startsWith('https://') ? '; Secure' : '';
const { q, one, run, insert, tx } = D;
const routes = [];
const route = (method, pattern, handler) => routes.push({ method, re: new RegExp('^' + pattern.replace(/:(\w+)/g, '(?<$1>[^/]+)') + '$'), handler });
const redirect = (res, to, h = {}) => { res.writeHead(303, { Location: to, ...h }); res.end(); };
const html = (res, s, status = 200) => { res.writeHead(status, { 'Content-Type': 'text/html; charset=utf-8' }); res.end(s); };
const json = (res, d, status = 200) => { res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' }); res.end(JSON.stringify(d)); };
const go = (res, to, m) => redirect(res, m ? `${to}${to.includes('?') ? '&' : '?'}msg=${encodeURIComponent(m)}` : to);
const needLogin = (res, m = 'Войдите, чтобы продолжить') => go(res, '/login', m);
const isLeader = (u) => u && ['leader', 'admin'].includes(u.role);
const notFound = (ctx, what) => render(ctx, { title: 'Не найдено', body: `<h1 class="${C.h1}">${what} не найдена</h1><a class="${C.ghost}" href="/">На главную</a>` }, 404);

// Картинки сайта (логотип, иллюстрации) хранятся в БД как пути в хранилище; кэшируем на минуту
let imgCache = { t: 0, v: {} };
async function images() {
  if (Date.now() - imgCache.t > 60000) { imgCache = { t: Date.now(), v: Object.fromEntries((await q('SELECT * FROM site_images')).map((r) => [r.key, r])) }; }
  return imgCache.v;
}
async function render(ctx, { title, body, path: p = '/', description, noindex, canonical }, status = 200) {
  html(ctx.res, layout({ title, body, user: ctx.user, path: p, msg: ctx.msg, images: await images(), description, noindex: noindex || status === 404 || PRIVATE_PATHS.has(ctx.url?.pathname), canonical: canonical ?? ctx.url?.pathname }), status);
}
const searchBox = (value = '', cls = '') => `<form action="/search" method="get" class="relative ${cls}"><span class="pointer-events-none absolute left-4 top-1/2 -translate-y-1/2 text-white/70">${icon('search')}</span><input name="q" value="${esc(value)}" placeholder="Поиск информации на сайте…" aria-label="Поиск" class="w-full rounded-2xl border border-white/20 bg-transparent py-3.5 pl-12 pr-4 text-sm font-medium outline-none placeholder:text-white/60 focus:border-pink"></form>`;
const arrowLink = `<span class="text-white/60">${icon('link', 'h-4 w-4')}</span>`;

async function categoryGrid(hl = 3) {
  const cats = await q('SELECT * FROM guide_categories ORDER BY sort_order');
  const previews = await q(`SELECT category_id, slug, title, badge FROM (
    SELECT category_id, slug, title, badge, ROW_NUMBER() OVER (PARTITION BY category_id ORDER BY sort_order, id) AS position
    FROM guides WHERE status='published'
  ) ranked WHERE position <= 3 ORDER BY category_id, position`);
  const cards = [];
  for (const c of cats) {
    const first = previews.filter((guide) => guide.category_id === c.id);
    cards.push(`<div class="${C.card}"><h${hl} class="text-lg font-bold">${c.emoji} ${esc(c.name)}</h${hl}><p class="${C.mute} mb-3">${esc(c.subtitle)}</p>${first.map((a) => `<a class="block py-1 text-sm text-white/70 hover:text-pink" href="/posts/${a.slug}">${esc(a.title)}${a.badge ? `<span class="${C.badge}">${a.badge}</span>` : ''}</a>`).join('')}<a class="mt-3 inline-block text-sm font-semibold text-pink" href="/category/${c.id}">Развернуть список →</a></div>`);
  }
  return `<div class="grid gap-5 md:grid-cols-2 lg:grid-cols-3">${cards.join('')}</div>`;
}

// ---------- Главная ----------
route('GET', '/', async (ctx) => {
  const [updates, totals] = await Promise.all([
    q("SELECT slug, title, summary FROM guides WHERE status='published' ORDER BY published_at DESC NULLS LAST, id DESC LIMIT 3"),
    one("SELECT (SELECT COUNT(*) FROM guides WHERE status='published') guides, (SELECT COUNT(*) FROM servers) servers, (SELECT COUNT(*) FROM catalog_items) items"),
  ]);
  const tiles = [
    ['/servers', 'server', 'Игровые серверы', 'Найди сервер и сравни его с другим.'],
    ['/catalog/businesses', 'case', 'Бизнесы', 'Изучи цены и рассчитай окупаемость.'],
    ['/catalog/vehicles', 'car', 'Транспорт', 'Подбери транспорт по типу и цене.'],
    ['/catalog/realties', 'home', 'Недвижимость', 'Посмотри цены на дома и квартиры.'],
    ['/jobs', 'tools', 'Работы', 'Узнай условия доступа к профессиям.'],
    ['/orgs', 'flag', 'Фракции', 'Изучи требования и подай заявку.'],
  ];
  return render(ctx, { title: 'Вики Majestic RP', description: 'Гайды по Majestic RP, игровые серверы, каталоги транспорта и недвижимости, фракции и калькулятор бизнеса.', body: `
<section class="hub-hero">
 <div><h1>Справочник<br><em>Majestic RP</em></h1>
 <p>Первые шаги, игровые серверы, фракции и экономика. Найди нужное перед входом в игру.</p>
 <div class="hub-actions"><a class="${C.btn}" href="/guides">Открыть гайды</a><a class="${C.ghost}" href="/compare">Сравнить серверы</a></div></div>
 <dl class="hub-stats"><div><dt>Гайды</dt><dd>${num(totals.guides)}</dd></div><div><dt>Серверы</dt><dd>${num(totals.servers)}</dd></div><div><dt>Позиции каталога</dt><dd>${num(totals.items)}</dd></div></dl>
</section>
<section class="mt-10"><h2 class="mb-4 text-2xl font-extrabold">Разделы справочника</h2>
<div class="hub-tiles">${tiles.map(([h, i, t, d]) => `<a href="${h}" class="hub-tile"><span class="hub-tile-icon" aria-hidden="true">${icon(i)}</span><div><h3>${t}</h3><p>${d}</p></div>${arrowLink}</a>`).join('')}</div></section>
<section class="mt-10"><h2 class="mb-4 text-2xl font-extrabold">Недавние публикации</h2><div class="${C.card} py-1">${updates.map(g => `<div class="${C.row}"><div><a class="font-semibold hover:text-pink" href="/posts/${esc(g.slug)}">${esc(g.title)}</a><p class="${C.mute}">${esc(g.summary || '')}</p></div>${arrowLink}</div>`).join('')}</div></section>` });
});

// ---------- Гайды, категории, статьи, поиск ----------
route('GET', '/guides', async (ctx) => render(ctx, { title: 'Гайды', description: 'Все гайды Majestic RP по категориям: подготовка, начало игры, банк, работы, лицензии, фракции и другие статьи вики.', path: '/guides', body: `<div class="mb-4 flex flex-wrap items-start justify-between gap-3"><h1 class="${C.h1}">Гайды</h1><a class="${C.btn}" href="/guides/new">Предложить гайд</a></div>${searchBox('', 'mb-8 max-w-xl')}${await categoryGrid(2)}` }));
route('GET', '/guides/new', async (ctx) => {
  if (!ctx.user) return needLogin(ctx.res);
  const [categories, drafts] = await Promise.all([
    q('SELECT id, name FROM guide_categories ORDER BY sort_order'),
    q("SELECT title, summary, body FROM guides WHERE author_id=? AND status='draft' ORDER BY id DESC", ctx.user.id),
  ]);
  return render(ctx, { title: 'Редактор гайда', path: '/guides', body: `
<h1 class="${C.h1}">Редактор гайда</h1>
<div class="grid gap-6 lg:grid-cols-[3fr_2fr]"><form method="post" class="${C.card}" action="/guides/new">
 <label class="${C.label}">Название<input class="${C.input}" name="title" minlength="5" maxlength="100" required></label>
 <label class="${C.label}">Категория<select class="${C.input} bg-ink" name="category" required>${categories.map(c => `<option value="${c.id}">${esc(c.name)}</option>`).join('')}</select></label>
 <label class="${C.label}">Краткое описание<input class="${C.input}" name="summary" maxlength="240"></label>
 <label class="${C.label}">Текст гайда<textarea class="${C.input}" name="body" minlength="30" maxlength="6000" rows="9" required></textarea></label>
 <button class="${C.btn}">Сохранить черновик</button>
</form>
<section class="${C.card}"><h2 class="mb-3 text-xl font-bold">Мои черновики</h2>
 ${drafts.map(d => `<details class="border-t border-white/15 py-3"><summary class="cursor-pointer font-semibold">${esc(d.title)}</summary><p class="${C.mute} mt-2">${esc(d.summary)}</p><p class="mt-2 whitespace-pre-wrap break-words">${esc(d.body)}</p></details>`).join('') || `<p class="${C.mute}">Черновиков пока нет.</p>`}
</section></div>` });
});
route('POST', '/guides/new', async ({ res, user, body }) => {
  if (!user) return needLogin(res);
  const title = (body.title || '').trim(), summary = (body.summary || '').trim();
  const text = (body.body || '').trim(), category = Number(body.category);
  if (title.length < 5 || title.length > 100 || summary.length > 240 || text.length < 30 ||
      text.length > 6000 || !Number.isSafeInteger(category) ||
      !(await one('SELECT id FROM guide_categories WHERE id=?', category))) {
    return go(res, '/guides/new', 'Проверьте название, категорию и длину текста.');
  }
  await run("INSERT INTO guides (slug,category_id,author_id,title,summary,body,status) VALUES (?,?,?,?,?,?,'draft')",
    'draft-' + randomUUID(), category, user.id, title, summary || null, text);
  return go(res, '/guides/new', 'Черновик сохранён');
});
route('GET', '/category/:id', async (ctx) => {
  const c = await one('SELECT * FROM guide_categories WHERE id=?', Number(ctx.params.id));
  if (!c) return notFound(ctx, 'Категория');
  const list = await q("SELECT * FROM guides WHERE category_id=? AND status='published' ORDER BY sort_order", c.id);
  return render(ctx, { title: c.name, description: `Гайды категории «${c.name}»: ${c.subtitle}`, path: '/guides', body: `<a href="/guides" class="${C.mute} hover:text-white">← Все категории</a><h1 class="${C.h1} mt-3">${c.emoji} ${esc(c.name)}</h1><p class="${C.mute} mb-6">${esc(c.subtitle)}</p><div class="${C.card} py-2">${list.map((g) => `<div class="${C.row}"><div><a href="/posts/${g.slug}" class="font-semibold hover:text-pink">${esc(g.title)}</a>${g.badge ? `<span class="${C.badge}">${g.badge}</span>` : ''}${g.summary ? `<div class="${C.mute}">${esc(g.summary)}</div>` : ''}</div>${g.views ? `<span class="${C.mute}">${num(g.views)} ${plural(g.views, ['просмотр', 'просмотра', 'просмотров'])}</span>` : ''}</div>`).join('')}</div>` });
});
route('GET', '/posts/:slug', async (ctx) => {
  const g = await one("SELECT g.*, c.name cat, c.emoji FROM guides g JOIN guide_categories c ON c.id=g.category_id WHERE g.slug=? AND g.status='published'", ctx.params.slug);
  if (!g) return notFound(ctx, 'Статья');
  const { html: text, toc } = V.md(g.body);
  const [prev, next, related] = [await one("SELECT slug, title FROM guides WHERE category_id=? AND sort_order<? AND status='published' ORDER BY sort_order DESC LIMIT 1", g.category_id, g.sort_order), await one("SELECT slug, title FROM guides WHERE category_id=? AND sort_order>? AND status='published' ORDER BY sort_order LIMIT 1", g.category_id, g.sort_order), await q("SELECT slug, title, views FROM guides WHERE category_id=? AND slug<>? AND status='published' ORDER BY views DESC LIMIT 4", g.category_id, g.slug)];
  const stub = g.body.startsWith('Подробное описание');
  return render(ctx, { title: g.title, description: g.summary || `Гайд Majestic RP: ${g.title}.`, path: '/guides', body: `<a href="/category/${g.category_id}" class="${C.mute} hover:text-white">← ${g.emoji} ${esc(g.cat)}</a>
<h1 class="${C.h1} mt-3">${esc(g.title)}${g.badge ? `<span class="${C.badge}">${g.badge}</span>` : ''}</h1>
<div class="mb-8 flex flex-wrap gap-5 text-sm text-white/60">${g.views ? `<span>${num(g.views)} ${plural(g.views, ['просмотр', 'просмотра', 'просмотров'])}</span>` : ''}${g.likes ? `<span>${g.likes} ${plural(g.likes, ['лайк', 'лайка', 'лайков'])}</span>` : ''}${g.published_at ? `<span>Публикация от ${dateRu(g.published_at)}</span>` : ''}</div>
<div class="grid gap-10 lg:grid-cols-[1fr_260px]"><article class="max-w-3xl">${g.summary ? `<p class="text-lg font-medium text-white/90">${esc(g.summary)}</p>` : ''}${stub ? `<div class="${C.card} my-4"><p class="text-white/70">${esc(g.body)}</p><a class="${C.btn} mt-4" href="${esc(g.source_url)}" rel="noopener">Открыть на Majestic Вики</a></div>` : text}
<div class="mt-12 flex justify-between gap-4 border-t border-white/10 pt-6 text-sm">${prev ? `<a class="hover:text-pink" href="/posts/${prev.slug}">← ${esc(prev.title)}</a>` : '<span></span>'}${next ? `<a class="text-right hover:text-pink" href="/posts/${next.slug}">${esc(next.title)} →</a>` : ''}</div></article>
<aside class="space-y-4 text-sm"><div class="${C.card} !p-5"><div class="text-xs font-semibold uppercase text-white/60">Категория</div><div class="mt-1 font-semibold">${g.emoji} ${esc(g.cat)}</div><div class="mt-4 text-xs font-semibold uppercase text-white/60">Время чтения</div><div class="mt-1 font-semibold">${g.reading_minutes} ${plural(g.reading_minutes, ['минута', 'минуты', 'минут'])}</div></div>
${toc.length ? `<div class="${C.card} !p-5"><div class="mb-2 text-xs font-semibold uppercase text-white/60">Содержание статьи</div>${toc.map((t) => `<a class="block py-1 text-white/70 hover:text-pink" href="#${t.id}">${esc(t.title)}</a>`).join('')}</div>` : ''}
${related.length ? `<div class="${C.card} !p-5"><div class="mb-2 text-xs font-semibold uppercase text-white/60">Похожие материалы</div>${related.map((r) => `<a class="block py-1 text-white/70 hover:text-pink" href="/posts/${r.slug}">${esc(r.title)}</a>`).join('')}</div>` : ''}
<a class="${C.ghost} w-full text-center" href="${esc(g.source_url)}" rel="noopener">Источник на Majestic Вики</a></aside></div>` });
});
route('GET', '/search', async (ctx) => {
  const query = (ctx.query.get('q') || '').trim().slice(0, 100);
  const term = '%' + query.replace(/[!%_]/g, '!$&') + '%';
  const [guides, items, servers] = query ? await Promise.all([
    q("SELECT slug, title, summary FROM guides WHERE status='published' AND (title LIKE ? ESCAPE '!' OR body LIKE ? ESCAPE '!') ORDER BY views DESC LIMIT 20", term, term),
    q("SELECT i.name, i.price, c.slug FROM catalog_items i JOIN catalog_categories c ON c.id=i.category_id WHERE i.name LIKE ? ESCAPE '!' ORDER BY i.name LIMIT 10", term),
    q("SELECT id, name, online FROM servers WHERE name LIKE ? ESCAPE '!' ORDER BY name LIMIT 10", term),
  ]) : [[], [], []];
  const result = (heading, rows) => rows.length ? `<section class="${C.card} py-4"><h2 class="text-xl font-bold">${heading}</h2>${rows.join('')}</section>` : '';
  const row = (href, title, meta) => `<div class="${C.row}"><div><a class="font-semibold hover:text-pink" href="${href}">${esc(title)}</a><p class="${C.mute}">${esc(meta)}</p></div></div>`;
  const sections = result('Гайды', guides.map(g => row('/posts/' + encodeURIComponent(g.slug), g.title, g.summary))) +
    result('Каталог', items.map(i => row('/catalog/' + encodeURIComponent(i.slug), i.name, money(i.price)))) +
    result('Серверы', servers.map(s => row('/compare?left=' + s.id, s.name, 'Онлайн по справочнику: ' + num(s.online))));
  return render(ctx, { title: 'Поиск', noindex: true, path: '/guides', body: `
<h1 class="${C.h1}">Поиск по справочнику</h1>
${searchBox(query, 'mb-8 max-w-xl')}
<div class="grid gap-4">${sections || `<p class="${C.mute}">${query ? 'Ничего не найдено.' : 'Введите название гайда, позиции каталога или сервера.'}</p>`}</div>` });
});

// ---------- Каталоги: бизнесы, недвижимость, транспорт; работы; серверы ----------
route('GET', '/catalog/:slug', async (ctx) => {
  const c = await one('SELECT * FROM catalog_categories WHERE slug=?', ctx.params.slug);
  if (!c) return notFound(ctx, 'Раздел');
  const types = (await q('SELECT DISTINCT subtype FROM catalog_items WHERE category_id=? ORDER BY subtype', c.id)).map((r) => r.subtype);
  const type = types.includes(ctx.query.get('type')) ? ctx.query.get('type') : '';
  const sort = ctx.query.get('sort') === 'asc' ? 'asc' : 'desc';
  const where = type ? 'category_id=? AND subtype=?' : 'category_id=?';
  const args = type ? [c.id, type] : [c.id];
  const total = (await one(`SELECT COUNT(*) n FROM catalog_items WHERE ${where}`, ...args)).n;
  const pages = Math.max(1, Math.ceil(total / PER_PAGE));
  const page = Math.min(pages, Math.max(1, Math.trunc(Number(ctx.query.get('page'))) || 1));
  const items = await q(`SELECT * FROM catalog_items WHERE ${where} ORDER BY price ${sort === 'asc' ? 'ASC' : 'DESC'}, id DESC LIMIT ${PER_PAGE} OFFSET ${(page - 1) * PER_PAGE}`, ...args);
  const href = (o) => { const p = new URLSearchParams(); const v = { type, sort, page: 1, ...o }; for (const k of ['type', 'sort', 'page']) if (v[k]) p.set(k, v[k]); return `/catalog/${c.slug}?${p}`; };
  const cats = await q('SELECT slug, name FROM catalog_categories ORDER BY id');
  return render(ctx, { title: c.name, description: `Каталог Majestic RP «${c.name}»: цены, фильтры и сортировка по типу и стоимости.`, path: '/catalog', body: `<h1 class="${C.h1}">Каталог: ${esc(c.name.toLowerCase())}</h1>
<div class="mb-4 flex flex-wrap gap-2">${cats.map((k) => `<a href="/catalog/${k.slug}" class="${k.slug === c.slug ? C.chipOn : C.chip}">${esc(k.name)}</a>`).join('')}</div>
<div class="mb-3 flex flex-wrap gap-2"><a href="${href({ type: '' })}" class="${type ? C.chip : C.chipOn}">Все типы</a>${types.map((t) => `<a href="${href({ type: t })}" class="${t === type ? C.chipOn : C.chip}">${esc(t)}</a>`).join('')}</div>
<div class="mb-6 flex flex-wrap gap-2"><a href="${href({ sort: 'desc' })}" class="${sort === 'desc' ? C.chipOn : C.chip}">Сначала дорогие</a><a href="${href({ sort: 'asc' })}" class="${sort === 'asc' ? C.chipOn : C.chip}">Сначала дешёвые</a></div>
<div class="${C.card} py-2">${items.map((i) => `<div class="${C.row}"><div><span class="font-semibold">${esc(i.name)}</span> <span class="${C.tag}">${esc(i.subtype)}</span><div class="${C.mute}">${esc(i.details || '')}</div></div><div class="flex items-center gap-4"><span class="font-bold text-pink">${money(i.price)}</span>${c.slug === 'businesses' ? `<a class="${C.ghost} !py-1.5" href="/calc?item=${i.id}">Посчитать</a>` : ''}</div></div>`).join('')}</div>
<div class="mt-5 flex flex-wrap items-center gap-4 text-sm text-white/60"><span>Найдено ${total}</span><span>Страница ${page} из ${pages}</span>${page > 1 ? `<a class="${C.ghost} !py-1.5" href="${href({ page: page - 1 })}">Назад</a>` : ''}${page < pages ? `<a class="${C.ghost} !py-1.5" href="${href({ page: page + 1 })}">Вперёд</a>` : ''}</div>` });
});
route('GET', '/compare', async (ctx) => {
  const servers = await q('SELECT id, name, online, opened_at, updated_at FROM servers ORDER BY name');
  const [left, right] = ['left', 'right'].map((key, index) =>
    servers.find(s => String(s.id) === ctx.query.get(key)) || servers[index]);
  const select = (name, label, chosen) => `<label class="${C.label}">${label}<select name="${name}" class="${C.input} bg-ink">${servers.map(s => `<option value="${s.id}" ${s.id === chosen?.id ? 'selected' : ''}>${esc(s.name)}</option>`).join('')}</select></label>`;
  const card = (s) => `<section class="${C.card}"><h2 class="mb-5 text-2xl font-bold">${esc(s.name)}</h2><dl class="hub-metrics"><div><dt>Онлайн</dt><dd>${num(s.online)}</dd></div><div><dt>Дата открытия</dt><dd>${dateRu(s.opened_at) || '—'}</dd></div><div><dt>Данные обновлены</dt><dd>${dateRu(s.updated_at) || '—'}</dd></div></dl></section>`;
  return render(ctx, { title: 'Сравнение серверов', path: '/compare', description: 'Сравните серверы Majestic RP по сохранённому онлайну, датам открытия и последнего обновления.', body: `
<h1 class="${C.h1}">Сравнение серверов</h1>
<p class="${C.mute} mb-6">Онлайн указан на дату обновления данных.</p>
${left && right ? `<form class="${C.card} mb-6" method="get" action="/compare"><div class="grid gap-4 sm:grid-cols-2">${select('left','Первый сервер',left)}${select('right','Второй сервер',right)}</div><button class="${C.btn}">Сравнить</button></form><div class="grid gap-4 sm:grid-cols-2">${card(left)}${card(right)}</div>` : `<p class="${C.mute}">Для сравнения нужны два сервера.</p>`}` });
});

route('GET', '/jobs', async (ctx) => {
  const legal = ctx.query.get('legal') === '0' ? 0 : ctx.query.get('legal') === '1' ? 1 : null;
  const jobs = await q(`SELECT * FROM jobs ${legal === null ? '' : 'WHERE is_legal = ?'} ORDER BY is_legal DESC, min_level, name`, ...(legal === null ? [] : [legal]));
  return render(ctx, { title: 'Работы', description: 'Список работ Majestic RP с уровнем доступа и условиями открытия: легальные и нелегальные профессии.', path: '/jobs', body: `<h1 class="${C.h1}">Работы</h1><p class="${C.mute} mb-5">Работа открывается с нужного уровня или после 2 ранга на одной из работ предыдущего этапа. <a class="text-pink" href="/posts/professii">Подробнее в гайде</a></p>
<div class="mb-6 flex flex-wrap gap-2"><a href="/jobs" class="${legal === null ? C.chipOn : C.chip}">Все</a><a href="/jobs?legal=1" class="${legal === 1 ? C.chipOn : C.chip}">Легальные</a><a href="/jobs?legal=0" class="${legal === 0 ? C.chipOn : C.chip}">Нелегальные</a></div>
<div class="${C.card} py-2">${jobs.map((j) => `<div class="${C.row}"><div><a href="/posts/${j.guide_slug}" class="font-semibold hover:text-pink">${esc(j.name)}</a> <span class="${j.is_legal ? C.tagOk : C.tagErr}">${j.is_legal ? 'Легальная' : 'Нелегальная'}</span><div class="${C.mute}">${j.prerequisite ? 'Или 2 ранг: ' + esc(j.prerequisite) : 'Стартовая работа'}</div></div><span class="${C.tag}">с ${j.min_level} уровня</span></div>`).join('')}</div>` });
});
route('GET', '/servers', async (ctx) => {
  const list = await q('SELECT * FROM servers ORDER BY online DESC');
  return render(ctx, { title: 'Серверы', description: 'Серверы Majestic RP: текущий онлайн и даты открытия всех 20 игровых серверов.', path: '/servers', body: `<h1 class="${C.h1}">Серверы</h1><p class="${C.mute} mb-6">Функционал на всех серверах одинаковый — выбирайте по онлайну. Всего серверов: ${list.length}.</p><div class="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">${list.map((s) => `<div class="${C.card} flex items-center gap-4 !p-4"><img src="${asset(s.icon_path)}" alt="Эмблема сервера ${esc(s.name)}" width="48" height="48" class="h-12 w-12"><div><div class="font-bold">${esc(s.name)}</div><div class="text-sm text-emerald-400">${num(s.online)} онлайн</div><div class="${C.mute}">${s.opened_at ? 'Открыт ' + dateRu(s.opened_at) : 'Тестовый сервер'}</div></div></div>`).join('')}</div><p class="${C.mute} mt-5">Онлайн на ${dateRu(list[0]?.updated_at)}.</p>` });
});

// ---------- Калькулятор окупаемости ----------
function calcPayback(f) {
  const inv = Number(f.investment), inc = Number(f.income), exp = Number(f.expense);
  if (![inv, inc, exp].every(Number.isFinite) || inv <= 0 || inc < 0 || exp < 0) return { error: 'Введите корректные числа: стоимость больше нуля, доход и расходы не меньше нуля.' };
  const perDay = inc - exp;
  if (perDay <= 0) return { error: 'Расходы не меньше дохода: такой бизнес не окупится.' };
  return { inv, inc, exp, perDay, days: Math.ceil(inv / perDay), refund: Math.round(inv * 0.75) };
}
async function calcPage(ctx, form, result) {
  const biz = await q("SELECT i.* FROM catalog_items i JOIN catalog_categories c ON c.id=i.category_id WHERE c.slug='businesses' ORDER BY i.subtype, i.id DESC");
  const saved = ctx.user ? await q('SELECT c.*, i.name FROM calculations c LEFT JOIN catalog_items i ON i.id=c.item_id WHERE user_id=? ORDER BY c.id DESC', ctx.user.id) : [];
  const v = (k) => esc(form[k] ?? '');
  return render(ctx, { title: 'Калькулятор бизнеса', description: 'Калькулятор окупаемости бизнеса Majestic RP: срок окупаемости с учётом возврата 75 % при продаже государству.', path: '/calc', body: `<h1 class="${C.h1}">Калькулятор окупаемости</h1><div class="grid gap-5 md:grid-cols-2">
<form class="${C.card}" method="post" action="/calc"><label class="${C.label}">Бизнес<select name="item" class="${C.input} bg-ink">${biz.map((b) => `<option value="${b.id}" ${String(form.item) === String(b.id) ? 'selected' : ''}>${esc(b.name)} — ${money(b.price)}</option>`).join('')}</select></label>
<label class="${C.label}">Стоимость покупки, $<input name="investment" type="number" min="1" value="${v('investment')}" required class="${C.input}"></label>
<label class="${C.label}">Доход за сутки, $<input name="income" type="number" min="0" value="${v('income')}" required class="${C.input}"></label>
<label class="${C.label}">Расходы за сутки (налог, закупки), $<input name="expense" type="number" min="0" value="${v('expense')}" required class="${C.input}"></label>
<p class="${C.mute} mb-4">Доход за сутки, месяц и год виден в объявлении бизнеса на маркетплейсе. Налог и закупки — в приложении «Мой бизнес».</p>
<label class="mb-4 flex items-center gap-2 text-sm"><input type="checkbox" name="save" value="1" class="h-4 w-4 accent-pink"> Сохранить расчёт</label><button class="${C.btn}">Рассчитать</button></form>
<div class="${C.card}"><h2 class="mb-2 text-lg font-bold">Результат</h2>${result?.error ? `<p class="text-red-400">${esc(result.error)}</p>` : result ? `<div class="text-5xl font-extrabold text-pink">${result.days} дн.</div><p class="mt-2">Прибыль в сутки: <b>${money(result.perDay)}</b></p><p class="${C.mute} mt-2">При продаже государству удерживается 25 %: вернётся ${money(result.refund)} (потеря ${money(result.inv - result.refund)}). Продажа другому игроку обычно выгоднее.</p>` : `<p class="${C.mute}">Заполните параметры слева.</p>`}
<h2 class="mb-1 mt-8 text-lg font-bold">Мои расчёты</h2>${ctx.user ? (saved.map((s) => `<div class="${C.row} !py-2"><span>${esc(s.name || 'Свой вариант')}: ${money(s.investment)}</span><span class="${C.tagOk}">${s.payback_days} дн.</span></div>`).join('') || `<p class="${C.mute}">Пока пусто.</p>`) : `<p class="${C.mute}">Войдите, чтобы сохранять расчёты.</p>`}</div></div>` });
}
route('GET', '/calc', async (ctx) => {
  const it = await one("SELECT i.* FROM catalog_items i JOIN catalog_categories c ON c.id=i.category_id WHERE i.id=? AND c.slug='businesses'", Number(ctx.query.get('item')) || 0);
  await calcPage(ctx, it ? { item: it.id, investment: it.price } : {}, null);
});
route('POST', '/calc', async (ctx) => {
  const r = calcPayback(ctx.body);
  if (!r.error && ctx.body.save) {
    if (!ctx.user) return needLogin(ctx.res, 'Войдите, чтобы сохранить расчёт');
    await run('INSERT INTO calculations (user_id,item_id,investment,income_per_day,expense_per_day,payback_days) VALUES (?,?,?,?,?,?)', ctx.user.id, Number(ctx.body.item) || null, r.inv, r.inc, r.exp, r.days);
  }
  await calcPage(ctx, ctx.body, r);
});

// ---------- Организации, заявки, отделы ----------
route('GET', '/orgs', async (ctx) => {
  const orgs = await q('SELECT o.*, (SELECT COUNT(*) FROM memberships m WHERE m.organization_id=o.id) members, (SELECT COUNT(*) FROM departments d WHERE d.organization_id=o.id) depts FROM organizations o ORDER BY o.id');
  return render(ctx, { title: 'Организации', description: 'Государственные организации Majestic RP: требования, набор, отделы и подача заявки.', path: '/orgs', body: `<h1 class="${C.h1}">Государственные организации</h1><div class="${C.card} py-2">${orgs.map((o) => `<div class="${C.row}"><div><span class="font-semibold">${esc(o.name)}</span> <span class="${C.tag}">${esc(o.type)}</span> ${o.is_recruiting ? `<span class="${C.tagOk}">Идёт набор</span>` : `<span class="${C.tag}">Набор закрыт</span>`}<div class="${C.mute}">Сотрудников: ${o.members} · отделов: ${o.depts}</div></div><a class="${C.ghost}" href="/orgs/${o.slug}">Открыть</a></div>`).join('')}</div><p class="mt-5"><a class="${C.ghost}" href="/applications">Мои заявки</a></p>` });
});
route('GET', '/orgs/:slug', async (ctx) => {
  const o = await one('SELECT o.*, u.username leader FROM organizations o LEFT JOIN users u ON u.id=o.leader_id WHERE o.slug=?', ctx.params.slug);
  if (!o) return notFound(ctx, 'Организация');
  const depts = await q('SELECT d.name, (SELECT COUNT(*) FROM memberships m WHERE m.department_id=d.id) n FROM departments d WHERE organization_id=? ORDER BY d.name', o.id);
  const chars = ctx.user ? await q('SELECT c.*, s.name server FROM characters c JOIN servers s ON s.id=c.server_id WHERE user_id=? ORDER BY c.id', ctx.user.id) : [];
  const form = !o.is_recruiting ? `<p class="${C.mute}">Набор в эту организацию закрыт.</p>`
    : !ctx.user ? `<a class="${C.btn}" href="/login">Войдите, чтобы подать заявку</a>`
    : !chars.length ? `<p class="${C.mute}">Сначала <a class="text-pink" href="/characters">создайте персонажа</a>.</p>`
    : `<form method="post" action="/orgs/${o.slug}/apply"><label class="${C.label}">Персонаж<select name="character" class="${C.input} bg-ink">${chars.map((c) => `<option value="${c.id}">${esc(c.name)} · ${esc(c.server)}${o.requires_certs ? ` · справки: ${c.has_physical_cert && c.has_mental_cert ? 'есть' : 'не все'}` : ''}</option>`).join('')}</select></label><label class="${C.label}">Почему вы хотите вступить<input name="message" required minlength="5" maxlength="500" class="${C.input}"></label><button class="${C.btn}">Отправить заявку</button></form>`;
  return render(ctx, { title: o.name, description: `${o.name}: ${o.description}`.slice(0, 200), path: '/orgs', body: `<a href="/orgs" class="${C.mute} hover:text-white">← Организации</a><h1 class="${C.h1} mt-3">${esc(o.name)}</h1><div class="grid gap-5 md:grid-cols-2"><div class="${C.card}"><p class="text-white/80">${esc(o.description)}</p><p class="my-3"><span class="${C.tag}">${esc(o.type)}</span></p><h2 class="mb-1 font-bold">Требования</h2><p class="${C.mute}">${o.requires_certs ? esc(o.requirements) : 'Справки о здоровье не требуются. Медицинские справки выдаёт сама эта организация.'}</p><h2 class="mb-1 mt-5 font-bold">Отделы</h2>${depts.map((d) => `<div class="${C.row} !py-2"><span>${esc(d.name)}</span><span class="${C.mute}">${d.n} чел.</span></div>`).join('') || `<p class="${C.mute}">Отделы ещё не созданы.</p>`}<p class="${C.mute} mt-4">Лидер: ${esc(o.leader || '—')} · <a class="text-pink" href="/posts/${o.slug}">статья</a></p></div><div class="${C.card}"><h2 class="mb-3 text-lg font-bold">Заявка</h2>${form}</div></div>` });
});
route('POST', '/orgs/:slug/apply', async (ctx) => {
  const { res, user, params, body } = ctx;
  if (!user) return needLogin(res, 'Войдите, чтобы подать заявку');
  const o = await one('SELECT * FROM organizations WHERE slug=?', params.slug);
  const c = await one('SELECT * FROM characters WHERE id=? AND user_id=?', Number(body.character), user.id);
  const back = (m) => go(res, `/orgs/${params.slug}`, m);
  if (!o || !c) return back('Организация или персонаж не найдены');
  if (!o.is_recruiting) return back('Набор закрыт');
  if (o.requires_certs && (!c.has_physical_cert || !c.has_mental_cert)) return back('Нужны обе медицинские справки (физическое и психическое здоровье)');
  if (await one('SELECT 1 x FROM memberships WHERE character_id=?', c.id)) return back('Персонаж уже состоит в организации');
  if (!body.message || body.message.trim().length < 5) return back('Напишите несколько слов о себе');
  if (await one('SELECT 1 x FROM applications WHERE character_id=? AND organization_id=?', c.id, o.id)) return back('Заявка от этого персонажа уже подана');
  await run('INSERT INTO applications (character_id, organization_id, message) VALUES (?,?,?)', c.id, o.id, body.message.trim());
  go(res, '/applications', 'Заявка отправлена');
});
route('GET', '/applications', async (ctx) => {
  if (!ctx.user) return needLogin(ctx.res, 'Войдите, чтобы увидеть заявки');
  const apps = await q('SELECT a.*, c.name char_name, o.name org_name FROM applications a JOIN characters c ON c.id=a.character_id JOIN organizations o ON o.id=a.organization_id WHERE c.user_id=? ORDER BY a.id DESC', ctx.user.id);
  return render(ctx, { title: 'Мои заявки', description: 'Ваши заявки в организации Majestic RP.', path: '/orgs', body: `<h1 class="${C.h1}">Мои заявки</h1><div class="${C.card} py-2">${apps.map((a) => `<div class="${C.row}"><div><div class="font-semibold">${esc(a.org_name)}</div><div class="${C.mute}">${esc(a.char_name)} · ${esc(a.message)}</div></div><span class="${a.status === 'accepted' ? C.tagOk : a.status === 'rejected' ? C.tagErr : C.tagWarn}">${statusRu[a.status]}</span></div>`).join('') || `<p class="py-4 ${C.mute}">Заявок пока нет.</p>`}</div>` });
});

// Панель лидера: заявки, отделы, назначение отдела с комментарием (система отделов вики)
const canManage = async (u, orgId) => u.role === 'admin' || !!(await one('SELECT 1 x FROM organizations WHERE id=? AND leader_id=?', orgId, u.id));
route('GET', '/leader', async (ctx) => {
  if (!isLeader(ctx.user)) return go(ctx.res, '/', 'Раздел доступен лидерам организаций');
  const orgs = await q(`SELECT * FROM organizations ${ctx.user.role === 'admin' ? '' : 'WHERE leader_id = ?'} ORDER BY id`, ...(ctx.user.role === 'admin' ? [] : [ctx.user.id]));
  const blocks = [];
  for (const o of orgs) {
    const depts = await q('SELECT * FROM departments WHERE organization_id=? ORDER BY name', o.id);
    const apps = await q("SELECT a.*, c.name char_name FROM applications a JOIN characters c ON c.id=a.character_id WHERE a.organization_id=? AND a.status='pending' ORDER BY a.id", o.id);
    const members = await q('SELECT m.*, c.name char_name, d.name dept FROM memberships m JOIN characters c ON c.id=m.character_id LEFT JOIN departments d ON d.id=m.department_id WHERE m.organization_id=? ORDER BY m.id', o.id);
    blocks.push(`<div class="${C.card} mb-5"><h2 class="mb-4 text-2xl font-bold">${esc(o.name)}</h2>
<h3 class="mb-1 font-bold">Заявки (${apps.length})</h3>${apps.map((a) => `<div class="${C.row}"><div><b>${esc(a.char_name)}</b><div class="${C.mute}">${esc(a.message)}</div></div><form method="post" action="/applications/${a.id}/decide" class="flex flex-wrap gap-2"><button class="${C.btn} !py-1.5" name="status" value="accepted">Принять</button><button class="${C.ghost} !py-1.5" name="status" value="revision">Доработка</button><button class="${C.ghost} !py-1.5" name="status" value="rejected">Отклонить</button></form></div>`).join('') || `<p class="${C.mute}">Новых заявок нет.</p>`}
<h3 class="mb-1 mt-6 font-bold">Отделы</h3>${depts.map((d) => `<div class="${C.row} !py-2"><span>${esc(d.name)}</span><form method="post" action="/departments/${d.id}/delete" onsubmit="return confirm('Удалить отдел?')"><button class="${C.ghost} !py-1">Удалить</button></form></div>`).join('') || `<p class="${C.mute}">Отделов нет.</p>`}
<form method="post" action="/departments" class="mt-3 flex flex-wrap gap-2"><input type="hidden" name="org" value="${o.id}"><input name="name" aria-label="Название нового отдела" placeholder="Название нового отдела" required maxlength="40" class="${C.input} !mt-0 max-w-xs"><button class="${C.btn}">+ Создать отдел</button></form>
<h3 class="mb-1 mt-6 font-bold">Сотрудники</h3>${members.map((m) => `<div class="${C.row}"><div><b>${esc(m.char_name)}</b><div class="${C.mute}">Отдел: ${esc(m.dept || 'не назначен')}${m.assign_comment ? ' · ' + esc(m.assign_comment) : ''}</div></div><form method="post" action="/memberships/${m.id}/assign" class="flex flex-wrap gap-2"><select name="department" aria-label="Отдел" class="${C.input} !mt-0 w-44 bg-ink">${depts.map((d) => `<option value="${d.id}">${esc(d.name)}</option>`).join('')}</select><input name="comment" aria-label="Причина назначения" placeholder="Причина назначения" required minlength="3" maxlength="120" class="${C.input} !mt-0 w-52"><button class="${C.btn}">Выдать отдел</button></form></div>`).join('') || `<p class="${C.mute}">Сотрудников пока нет.</p>`}</div>`);
  }
  return render(ctx, { title: 'Панель лидера', description: 'Панель лидера организации: заявки, отделы и сотрудники.', path: '/leader', body: `<h1 class="${C.h1}">Панель лидера</h1><p class="${C.mute} mb-6">Правила — в статье <a class="text-pink" href="/posts/sistema-otdelov">«Система отделов»</a>.</p>${blocks.join('') || `<p class="${C.mute}">У вас нет организаций.</p>`}` });
});
route('POST', '/applications/:id/decide', async (ctx) => {
  const { res, user, params, body } = ctx;
  if (!isLeader(user)) return go(res, '/');
  const a = await one('SELECT * FROM applications WHERE id=?', Number(params.id));
  if (!a || !['accepted', 'rejected', 'revision'].includes(body.status) || !(await canManage(user, a.organization_id))) return go(res, '/leader', 'Нет доступа к заявке');
  await tx(async (t) => {
    await t.run('UPDATE applications SET status=?, decided_at=? WHERE id=?', body.status, new Date().toISOString(), a.id);
    if (body.status === 'accepted') await t.run('INSERT INTO memberships (character_id, organization_id, assigned_by) VALUES (?,?,?) ON CONFLICT DO NOTHING', a.character_id, a.organization_id, user.id);
  });
  go(res, '/leader', 'Решение сохранено');
});
route('POST', '/departments', async (ctx) => {
  const { res, user, body } = ctx; const name = (body.name || '').trim();
  if (!isLeader(user) || !(await canManage(user, Number(body.org)))) return go(res, '/');
  if (!name) return go(res, '/leader', 'Введите название отдела');
  if (await one('SELECT 1 x FROM departments WHERE organization_id=? AND name=?', Number(body.org), name)) return go(res, '/leader', 'Такой отдел уже существует');
  await run('INSERT INTO departments (organization_id, name) VALUES (?,?)', Number(body.org), name);
  go(res, '/leader', 'Отдел создан');
});
route('POST', '/departments/:id/delete', async (ctx) => {
  const d = await one('SELECT * FROM departments WHERE id=?', Number(ctx.params.id));
  if (!isLeader(ctx.user) || !d || !(await canManage(ctx.user, d.organization_id))) return go(ctx.res, '/');
  await run('DELETE FROM departments WHERE id=?', d.id); go(ctx.res, '/leader', 'Отдел удалён');
});
route('POST', '/memberships/:id/assign', async (ctx) => {
  const { res, user, params, body } = ctx;
  const m = await one('SELECT m.*, c.user_id FROM memberships m JOIN characters c ON c.id=m.character_id WHERE m.id=?', Number(params.id));
  if (!isLeader(user) || !m || !(await canManage(user, m.organization_id))) return go(res, '/');
  if (m.user_id === user.id) return go(res, '/leader', 'Назначить отдел самому себе нельзя');
  const d = await one('SELECT * FROM departments WHERE id=? AND organization_id=?', Number(body.department), m.organization_id);
  if (!d || !body.comment || body.comment.trim().length < 3) return go(res, '/leader', 'Выберите отдел и укажите причину');
  await run('UPDATE memberships SET department_id=?, assign_comment=?, assigned_by=? WHERE id=?', d.id, body.comment.trim(), user.id, m.id);
  go(res, '/leader', 'Отдел назначен');
});

// ---------- События ----------
route('GET', '/events', async (ctx) => {
  const list = await q('SELECT e.*, g.slug, (SELECT 1 FROM user_events ue WHERE ue.event_id=e.id AND ue.user_id=?) mine FROM events e LEFT JOIN guides g ON g.id=e.guide_id ORDER BY e.id', ctx.user?.id ?? 0);
  return render(ctx, { title: 'События', description: 'Тематические события, противостояния и обновления Majestic RP: следите за теми, что вам интересны.', path: '/events', body: `<h1 class="${C.h1}">Тематические события</h1><div class="${C.card} py-2">${list.map((e) => `<div class="${C.row}"><div><span class="font-semibold">${esc(e.title)}</span> <span class="${C.tag}">${kindRu[e.kind]}</span><div class="${C.mute}">${esc(e.period_label)} · ${esc(e.description)}${e.slug ? ` · <a class="text-pink" href="/posts/${e.slug}">статья</a>` : ''}</div></div><form method="post" action="/events/${e.id}/toggle"><button class="${e.mine ? C.btn : C.ghost} !py-1.5">${e.mine ? 'Слежу ✓' : 'Следить'}</button></form></div>`).join('')}</div>` });
});
route('POST', '/events/:id/toggle', async (ctx) => {
  if (!ctx.user) return needLogin(ctx.res, 'Войдите, чтобы следить за событиями');
  const id = Number(ctx.params.id);
  if (!(await one('SELECT 1 x FROM events WHERE id=?', id))) return go(ctx.res, '/events');
  if (await one('SELECT 1 x FROM user_events WHERE user_id=? AND event_id=?', ctx.user.id, id)) await run('DELETE FROM user_events WHERE user_id=? AND event_id=?', ctx.user.id, id);
  else await run('INSERT INTO user_events (user_id, event_id) VALUES (?,?)', ctx.user.id, id);
  go(ctx.res, '/events');
});

// ---------- Персонажи ----------
route('GET', '/characters', async (ctx) => {
  if (!ctx.user) return needLogin(ctx.res, 'Войдите, чтобы увидеть персонажей');
  const chars = await q(`SELECT c.*, s.name server, o.short_name org, d.name dept, (SELECT COALESCE(SUM(CASE kind WHEN 'income' THEN amount ELSE -amount END),0) FROM transactions t WHERE t.character_id=c.id) balance FROM characters c JOIN servers s ON s.id=c.server_id LEFT JOIN memberships m ON m.character_id=c.id LEFT JOIN organizations o ON o.id=m.organization_id LEFT JOIN departments d ON d.id=m.department_id WHERE c.user_id=? ORDER BY c.id`, ctx.user.id);
  const cards = [];
  for (const c of chars) {
    const props = await q('SELECT i.name, p.purchase_price FROM properties p JOIN catalog_items i ON i.id=p.item_id WHERE p.character_id=?', c.id);
    cards.push(`<div class="${C.card} mb-4"><h2 class="text-lg font-bold">${esc(c.name)} <span class="${C.tag}">${esc(c.server)}</span></h2><p class="${C.mute}">${c.age} лет · уровень ${c.level} · ${c.org ? `${esc(c.org)}${c.dept ? ' / ' + esc(c.dept) : ''}` : 'без организации'}</p><p class="my-2 text-white/80">${esc(c.bio || '')}</p><p class="mb-2 flex flex-wrap gap-2"><span class="${c.has_physical_cert ? C.tagOk : C.tag}">Физ. здоровье: ${c.has_physical_cert ? 'справка есть' : 'нет'}</span><span class="${c.has_mental_cert ? C.tagOk : C.tag}">Психика: ${c.has_mental_cert ? 'справка есть' : 'нет'}</span></p><p><b>Баланс:</b> <span class="text-pink">${money(c.balance)}</span></p><p class="${C.mute}">Имущество: ${props.map((p) => `${esc(p.name)} (${money(p.purchase_price)})`).join(', ') || 'пока нет'}</p></div>`);
  }
  const servers = await q('SELECT * FROM servers ORDER BY name');
  return render(ctx, { title: 'Персонажи', description: 'Ваши персонажи Majestic RP: серверы, справки о здоровье, баланс и имущество.', path: '/characters', body: `<h1 class="${C.h1}">Персонажи</h1><div class="grid gap-5 md:grid-cols-2"><div>${cards.join('') || `<p class="${C.mute}">Персонажей пока нет.</p>`}</div>
<form class="${C.card} h-fit" method="post" action="/characters"><h2 class="mb-3 text-lg font-bold">Новый персонаж</h2><label class="${C.label}">Имя и фамилия<input name="name" required maxlength="40" class="${C.input}"></label><label class="${C.label}">Сервер<select name="server" class="${C.input} bg-ink">${servers.map((s) => `<option value="${s.id}">${esc(s.name)}</option>`).join('')}</select></label><label class="${C.label}">Возраст (18–90)<input name="age" type="number" min="18" max="90" required class="${C.input}"></label><label class="${C.label}">Биография<input name="bio" maxlength="300" class="${C.input}"></label>
<label class="mb-3 flex items-center gap-2 text-sm"><input type="checkbox" name="phys" value="1" class="accent-pink"> Справка о физическом здоровье (2 500 $)</label><label class="mb-4 flex items-center gap-2 text-sm"><input type="checkbox" name="ment" value="1" class="accent-pink"> Справка о психическом здоровье (5 000 $)</label><button class="${C.btn}">Создать</button></form></div>` });
});
route('POST', '/characters', async (ctx) => {
  const { res, user, body } = ctx; if (!user) return needLogin(res);
  const age = Number(body.age), name = (body.name || '').trim(), server = Number(body.server);
  if (!name || !Number.isInteger(age) || age < 18 || age > 90 || !(await one('SELECT 1 x FROM servers WHERE id=?', server))) return go(res, '/characters', 'Проверьте имя, сервер и возраст (18–90)');
  if (await one('SELECT 1 x FROM characters WHERE user_id=? AND name=?', user.id, name)) return go(res, '/characters', 'Персонаж с таким именем уже есть');
  await run('INSERT INTO characters (user_id,server_id,name,age,bio,has_physical_cert,has_mental_cert) VALUES (?,?,?,?,?,?,?)', user.id, server, name, age, (body.bio || '').trim() || null, body.phys ? 1 : 0, body.ment ? 1 : 0);
  go(res, '/characters', 'Персонаж создан');
});

// ---------- Вход / регистрация ----------
const authPage = (ctx, title, action, fields, button) => render(ctx, { title, noindex: true, description: `${title} в Majestic Hub.`, path: '/login', body: `<h1 class="${C.h1}">${title}</h1><form class="${C.card} max-w-md" method="post" action="${action}">${fields}<button class="${C.btn}">${button}</button></form>` });
const cookie = (id) => `sid=${signSession(id)}; HttpOnly; SameSite=Lax; Path=/; Max-Age=604800${SECURE_COOKIE}`;
const field = (label, name, extra = '') => `<label class="${C.label}">${label}<input name="${name}" ${extra} class="${C.input}"></label>`;
route('GET', '/login', (ctx) => authPage(ctx, 'Вход', '/login', field('Никнейм', 'username', 'required') + field('Пароль', 'password', 'type="password" required') + `<p class="${C.mute} mb-4">Нет аккаунта? <a class="text-pink" href="/register">Регистрация</a></p>`, 'Войти'));
route('POST', '/login', async ({ res, body }) => {
  const u = await one('SELECT * FROM users WHERE username = ?', (body.username || '').trim());
  if (!u || !verifyPassword(body.password || '', u.password_hash)) return go(res, '/login', 'Неверный никнейм или пароль');
  redirect(res, '/', { 'Set-Cookie': cookie(u.id) });
});
route('POST', '/logout', ({ res }) => redirect(res, '/', { 'Set-Cookie': `sid=; HttpOnly; SameSite=Lax; Path=/; Max-Age=0${SECURE_COOKIE}` }));
route('GET', '/register', (ctx) => authPage(ctx, 'Регистрация', '/register', field('Никнейм', 'username', 'required minlength="3" maxlength="20"') + field('Email', 'email', 'type="email" required') + field('Пароль (от 8 символов)', 'password', 'type="password" required minlength="8"'), 'Создать аккаунт'));
route('POST', '/register', async ({ res, body }) => {
  const { username = '', email = '', password = '' } = body;
  if (username.trim().length < 3 || !/^\S+@\S+\.\S+$/.test(email) || password.length < 8) return go(res, '/register', 'Проверьте никнейм, email и пароль (от 8 символов)');
  if (await one('SELECT 1 x FROM users WHERE username=? OR email=?', username.trim(), email.trim().toLowerCase())) return go(res, '/register', 'Такой никнейм или email уже используется');
  const id = await insert('INSERT INTO users (username,email,password_hash) VALUES (?,?,?)', username.trim(), email.trim().toLowerCase(), hashPassword(password));
  redirect(res, '/', { 'Set-Cookie': cookie(id) });
});

// ---------- API ----------
route('GET', '/robots.txt', ({ res }) => {
  // Закрыты от сканирования только служебные и закрытые (после входа) адреса. Страницы с noindex
  // (/login, /register, /search) НЕ закрываются здесь, иначе робот не увидит метатег noindex.
  const txt = ['User-agent: *', 'Disallow: /api/', 'Disallow: /applications', 'Disallow: /leader', 'Disallow: /characters', 'Disallow: /guides/new', '', `Sitemap: ${V.SITE_URL()}/sitemap.xml`, ''].join('\n');
  res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' }); res.end(txt);
});
route('GET', '/sitemap.xml', async ({ res }) => {
  const base = V.SITE_URL();
  const urls = ['/', '/guides', '/calc', '/orgs', '/servers', '/jobs', '/events', '/compare'].map((p) => ({ p }));
  for (const c of await q('SELECT slug FROM catalog_categories ORDER BY id')) urls.push({ p: `/catalog/${c.slug}` });
  for (const c of await q('SELECT id FROM guide_categories ORDER BY sort_order')) urls.push({ p: `/category/${c.id}` });
  for (const o of await q('SELECT slug FROM organizations ORDER BY id')) urls.push({ p: `/orgs/${o.slug}` });
  for (const g of await q("SELECT slug, published_at FROM guides WHERE status = 'published' ORDER BY category_id, sort_order")) urls.push({ p: `/posts/${g.slug}`, lastmod: g.published_at ? String(g.published_at).slice(0, 10) : null });
  const xml = '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n' + urls.map((u) => `  <url><loc>${esc(base + u.p)}</loc>${u.lastmod ? `<lastmod>${u.lastmod}</lastmod>` : ''}</url>`).join('\n') + '\n</urlset>\n';
  res.writeHead(200, { 'Content-Type': 'application/xml; charset=utf-8' }); res.end(xml);
});
route('GET', '/api/health', async ({ res }) => {
  try {
    await one('SELECT 1 FROM users LIMIT 1');
    json(res, { status: 'ok', db: D.kind, time: new Date().toISOString() });
  } catch (error) {
    console.error('Проверка БД:', error.message);
    json(res, { status: 'unavailable', db: D.kind }, 503);
  }
});
route('GET', '/api/catalog', async ({ res }) => json(res, await q('SELECT i.id, c.slug AS category, i.name, i.subtype, i.price, i.details FROM catalog_items i JOIN catalog_categories c ON c.id=i.category_id ORDER BY c.id, i.price DESC')));
route('GET', '/api/servers', async ({ res }) => json(res, await q('SELECT name, online, opened_at, updated_at FROM servers ORDER BY online DESC')));
route('GET', '/api/guides', async ({ res }) => json(res, await q("SELECT slug, title, category_id, views, published_at FROM guides WHERE status='published' ORDER BY category_id, sort_order")));

// ---------- HTTP-сервер ----------
const readBody = (req) => new Promise((resolve) => { let d = ''; req.on('data', (c) => { d += c; if (d.length > 1e5) req.destroy(); }); req.on('end', () => resolve(Object.fromEntries(new URLSearchParams(d)))); });
const cookies = (req) => Object.fromEntries((req.headers.cookie || '').split(';').map((c) => c.trim().split(/=(.*)/s).slice(0, 2)).filter((x) => x[0]));
const MIME = { '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp' };
const ROOT = __dirname;
function serveStatic(url, res) {
  let file = null, type = null;
  if (url.pathname === '/app.css') { file = path.join(ROOT, 'public', 'app.css'); type = 'text/css; charset=utf-8'; }
  else if (url.pathname.startsWith('/assets/')) { file = path.join(ROOT, 'assets', path.normalize(decodeURIComponent(url.pathname.slice(8)))); type = MIME[path.extname(file)]; if (!file.startsWith(path.join(ROOT, 'assets')) || !type) return false; }
  if (!file || !fs.existsSync(file)) return false;
  res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'public, max-age=3600' }); res.end(fs.readFileSync(file)); return true;
}
http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url, 'http://localhost');
    if (url.pathname.startsWith('/api/')) res.setHeader('X-Robots-Tag', 'noindex, nofollow'); // ответы API не должны попадать в поиск
    if (req.method === 'GET' && serveStatic(url, res)) return;
    const uid = readSession(cookies(req).sid);
    if (uid || PRIVATE_PATHS.has(url.pathname)) res.setHeader('Cache-Control', 'private, no-store');
    const user = uid ? await one('SELECT id, username, role FROM users WHERE id = ?', uid) : null;
    for (const r of routes) {
      const m = r.method === req.method && url.pathname.match(r.re);
      if (!m) continue;
      const body = req.method === 'POST' ? await readBody(req) : {};
      return await r.handler({ req, res, url, query: url.searchParams, params: m.groups || {}, body, user, msg: url.searchParams.get('msg') });
    }
    await render({ res, user }, { title: 'Не найдено', body: `<h1 class="${C.h1}">Страница не найдена</h1><a class="${C.ghost}" href="/">На главную</a>` }, 404);
  } catch (e) { console.error(e); if (!res.headersSent) html(res, '<h1>Что-то пошло не так</h1>', 500); }
}).listen(PORT, HOST, () => console.log(`Majestic Hub: http://localhost:${PORT} (${D.kind})`));