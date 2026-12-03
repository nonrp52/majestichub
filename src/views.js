'use strict';
// Серверные шаблоны страниц. Оформление - классы Tailwind CSS (стиль Majestic Вики).
const esc = (s) => String(s ?? '').replace(/[\u2013\u2014]/g, '-').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const money = (n) => '$' + Number(n).toLocaleString('ru-RU').replace(/\u00a0/g, ' ');
const num = (n) => Number(n).toLocaleString('ru-RU').replace(/\u00a0/g, ' ');
const dateRu = (s) => (s ? String(s).slice(0, 10).split('-').reverse().join('.') : '');
const plural = (n, [a, b, c]) => { const m = n % 100, d = n % 10; return m > 10 && m < 15 ? c : d === 1 ? a : d > 1 && d < 5 ? b : c; };
const asset = (p) => `${(process.env.ASSETS_BASE_URL || '/assets').replace(/\/$/, '')}/${p}`;

// Повторяющиеся наборы классов Tailwind
const C = {
  card: 'rounded-2xl border border-white/15 p-6',
  cardHover: 'block rounded-2xl border border-white/15 p-6 transition hover:border-pink/70 hover:bg-white/[0.03]',
  btn: 'inline-block cursor-pointer rounded-xl bg-pink-600 px-5 py-2.5 text-sm font-semibold text-white transition hover:bg-pink-700',
  ghost: 'inline-block cursor-pointer rounded-xl border border-white/20 px-4 py-2 text-sm font-semibold text-white transition hover:bg-white/10',
  input: 'mt-1 w-full rounded-xl border border-white/20 bg-transparent px-4 py-2.5 text-sm text-white outline-none placeholder:text-white/60 focus:border-pink',
  label: 'mb-4 block text-sm font-medium text-white/80',
  h1: 'mb-3 text-3xl font-extrabold md:text-4xl',
  mute: 'text-sm text-white/60',
  row: 'flex flex-wrap items-center justify-between gap-3 border-b border-white/10 py-4 last:border-0',
  tag: 'inline-block rounded-full bg-white/10 px-3 py-0.5 text-xs text-white/70',
  tagOk: 'inline-block rounded-full bg-emerald-500/15 px-3 py-0.5 text-xs text-emerald-400',
  tagWarn: 'inline-block rounded-full bg-pink/15 px-3 py-0.5 text-xs text-pink',
  tagErr: 'inline-block rounded-full bg-red-500/15 px-3 py-0.5 text-xs text-red-400',
  badge: 'ml-2 rounded-full bg-pink-600 px-2 py-0.5 align-middle text-[10px] font-bold uppercase text-white',
  chip: 'rounded-full border border-white/15 px-4 py-1.5 text-sm text-white/70 transition hover:bg-white/10',
  chipOn: 'rounded-full border border-pink bg-pink-600 px-4 py-1.5 text-sm font-semibold text-white',
};

const ICONS = {
  server: '<path d="M4 5h16v5H4zM4 14h16v5H4zM7 7.5h.01M7 16.5h.01"/>',
  home: '<path d="M4 20V8l8-5 8 5v12zM9 20v-6h6v6"/>',
  case: '<path d="M4 8h16v11H4zM9 8V5h6v3M4 13h16"/>',
  car: '<path d="M5 16l1.5-5h11L19 16M4 16h16v3H4zM7 19v1M17 19v1"/>',
  calc: '<path d="M6 3h12v18H6zM9 7h6M9 11h.01M12 11h.01M15 11h.01M9 15h.01M12 15h.01M15 15h.01"/>',
  flag: '<path d="M5 21V4M5 5h12l-2 4 2 4H5"/>',
  user: '<path d="M12 12a4 4 0 100-8 4 4 0 000 8zM5 20c1-4 4-5 7-5s6 1 7 5"/>',
  tools: '<path d="M14 6a4 4 0 005 5l-9 9-3-3zM4 20l3-3"/>',
  cal: '<path d="M5 6h14v14H5zM5 10h14M9 3v4M15 3v4"/>',
  link: '<path d="M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>',
  moon: '<path d="M20 14A8 8 0 0110 4a8 8 0 1010 10z"/>',
  globe: '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18"/>',
};
const icon = (n, cls = 'h-5 w-5') => `<svg class="${cls}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${ICONS[n]}</svg>`;

const NAV = [['/guides', 'Гайды'], ['/servers', 'Серверы'], ['/compare', 'Сравнение'], ['/orgs', 'Фракции'], ['/events', 'События'], ['/calc', 'Калькулятор']];
const CATALOGS = [['/catalog/realties', 'Недвижимость', 'home'], ['/catalog/businesses', 'Бизнесы', 'case'], ['/catalog/vehicles', 'Транспорт', 'car'], ['/jobs', 'Работы', 'tools'], ['/servers', 'Серверы', 'server']];

const SITE_URL = () => (process.env.SITE_URL || `http://localhost:${Number(process.env.PORT) || 3000}`).replace(/\/$/, '');
const DEFAULT_DESC = 'Majestic Hub - вики-помощник игрока Majestic RP: гайды, каталоги цен, калькулятор окупаемости бизнеса, организации и серверы.';

function layout({ title, body, user, path = '/', msg, images = {}, description, noindex = false, canonical }) {
  const logo = asset(images.logo?.path || 'site/logo.png');
  const desc = description || DEFAULT_DESC;
  const on = (h) => path === h || path.startsWith(h + '/');
  const navLink = (h, t) => `<a href="${h}" class="rounded-lg px-3 py-2 text-sm font-semibold transition hover:text-white ${on(h) ? 'text-white' : 'text-white/60'}">${t}</a>`;
  const accountLinks = user ? navLink('/characters', 'Персонажи') +
    (['leader', 'admin'].includes(user.role) ? navLink('/leader', 'Панель лидера') : '') : '';
  const auth = user
    ? `<form method="post" action="/logout"><button class="${C.ghost}" title="Выйти">${esc(user.username)} · выйти</button></form>`
    : `<a href="/login" class="${C.btn}">Войти</a>`;
  return `<!DOCTYPE html><html lang="ru"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#0e1420"><title>${esc(title)} - Majestic Hub</title>
<meta name="description" content="${esc(desc)}">${noindex ? '\n<meta name="robots" content="noindex, nofollow">' : `\n<link rel="canonical" href="${esc(SITE_URL() + (canonical ?? path))}">`}
<meta property="og:title" content="${esc(title)} - Majestic Hub"><meta property="og:type" content="website"><meta property="og:url" content="${esc(SITE_URL() + (canonical ?? path))}"><meta property="og:image" content="${esc(SITE_URL() + '/assets/site/logo.png')}"><meta property="og:image:alt" content="Логотип Majestic Hub"><meta property="og:description" content="${esc(desc)}"><meta property="og:site_name" content="Majestic Hub">
<link rel="icon" href="${logo}"><link rel="stylesheet" href="/app.css"></head>
<body class="min-h-screen bg-ink font-sans text-white antialiased">
<a class="sr-only focus:not-sr-only focus:inline-block focus:p-3" href="#main-content">К содержимому</a>
<header class="hub-header">
<div class="hub-top">
 <a href="/" class="hub-brand" aria-label="Majestic Hub - главная"><span aria-hidden="true">M</span>Majestic <b>Hub</b></a>
 <form action="/search" method="get" role="search" class="hub-search"><label class="sr-only" for="top-search">Поиск по справочнику</label><input id="top-search" name="q" placeholder="Поиск по справочнику" required maxlength="100"><button aria-label="Найти">${icon('search')}</button></form>
 <div class="hub-auth">${auth}</div>
</div>
 <nav class="hub-nav" aria-label="Основная навигация">
  <details class="relative"><summary class="flex cursor-pointer list-none items-center gap-1 rounded-lg px-3 py-2 text-sm font-semibold text-white/60 transition hover:text-white">Каталоги <span class="text-[10px]">▾</span></summary>
   <div class="absolute left-0 z-20 mt-2 w-56 rounded-2xl border border-white/15 bg-ink p-2 shadow-xl">${CATALOGS.map(([h, t, i]) => `<a href="${h}" class="flex items-center gap-3 rounded-xl px-3 py-2 text-sm text-white/80 hover:bg-white/10">${icon(i, 'h-4 w-4')}${t}</a>`).join('')}</div></details>
  ${NAV.map(([h, t]) => navLink(h, t)).join('')}${accountLinks}</nav>
</header>
<main id="main-content" tabindex="-1" class="mx-auto max-w-[1180px] px-6 pb-20 pt-8">${msg ? `<div class="mb-6 rounded-xl bg-pink-600 px-4 py-3 text-sm font-semibold">${esc(msg)}</div>` : ''}${body}</main>
<footer class="hub-footer"><strong>Majestic Hub</strong><span>Учебный справочник по Majestic RP</span><a href="/guides">Разделы вики</a></footer>
</body></html>`;
}

// Разбор текста статей: «## заголовок», списки «- » и «1. », цитаты «> », абзацы
function md(text) {
  const toc = []; let i = 0;
  const html = String(text).split(/\n\s*\n/).map((block) => {
    const b = block.trim();
    if (b.startsWith('## ')) { const id = 's' + ++i; toc.push({ id, title: b.slice(3) }); return `<h2 id="${id}" class="mb-3 mt-10 text-2xl font-bold">${esc(b.slice(3))}</h2>`; }
    if (/^- /.test(b)) return `<ul class="my-4 list-disc space-y-1.5 pl-6 text-white/80">${b.split('\n').map((l) => `<li>${esc(l.replace(/^- /, ''))}</li>`).join('')}</ul>`;
    if (/^\d+\. /.test(b)) return `<ol class="my-4 list-decimal space-y-1.5 pl-6 text-white/80">${b.split('\n').map((l) => `<li>${esc(l.replace(/^\d+\. /, ''))}</li>`).join('')}</ol>`;
    if (b.startsWith('> ')) return `<blockquote class="my-5 rounded-r-xl border-l-4 border-pink bg-white/5 px-5 py-3 text-white/90">${esc(b.replace(/^> /gm, ''))}</blockquote>`;
    return `<p class="my-4 leading-7 text-white/80">${esc(b).replace(/\n/g, '<br>')}</p>`;
  }).join('');
  return { html, toc };
}

const statusRu = { pending: 'На рассмотрении', accepted: 'Принята', rejected: 'Отклонена', revision: 'Нужна доработка' };
const kindRu = { thematic: 'Тематическое событие', war: 'Противостояние', update: 'Обновление', event: 'Мероприятие' };

module.exports = { SITE_URL, esc, money, num, dateRu, plural, asset, C, icon, CATALOGS, layout, md, statusRu, kindRu };
