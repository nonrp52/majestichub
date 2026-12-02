# Majestic Hub

Вики-помощник игрока Majestic RP (GTA V): гайды, каталоги цен, работы, серверы, калькулятор окупаемости, организации и персонажи.
Оформление — Tailwind CSS, данные — Supabase (PostgreSQL) или локальная SQLite.

## Что внутри
- 13 категорий и 109 статей Majestic Вики. Полный текст перенесён у 22 статей (подготовка, начало игры, банк, маркетплейс, рынок, подписка, работы, лицензии, телефон, фракция EMS, система отделов, бизнесы и др.), у остальных — заголовок и ссылка на оригинал.
- Каталоги: бизнесы, недвижимость, транспорт (фильтры, сортировка, страницы), 23 работы с уровнями доступа, 20 серверов с онлайном и датами открытия.
- Калькулятор окупаемости (с учётом возврата 75 % при продаже бизнеса государству).
- Фракции, заявки (справки о здоровье нужны всем фракциям, кроме EMS и WN), панель лидера с системой отделов.

## Быстрый старт (локально, SQLite)
Нужен Node.js 22.5+.
```bash
cp .env.example .env          # задайте SESSION_SECRET
npm run db:init               # создаёт db/majestic_hub.db
npm start                     # http://localhost:3000
npm test
```
Демо-пользователи (пароль `demo1234`): `tony`, `dmitry`, `alina` — игроки; `viktoria` — лидер; `moder`, `admin`.

## Tailwind
Файл `public/app.css` уже собран. Если меняете классы в `src/*.js`:
```bash
npm install
npm run build:css
```

## Supabase
1. Создайте проект на supabase.com. В **Project Settings → Database → Connection string (URI)** скопируйте строку подключения и вставьте в `.env` как `DATABASE_URL`.
2. `npm install` (ставит `pg`), затем `npm run db:supabase` — создаст 18 таблиц (с включённым RLS) и загрузит данные. Пересоздать: `npm run db:supabase -- --reset`.
3. Картинки: в `.env` задайте `SUPABASE_URL` и `SUPABASE_SERVICE_KEY` (Project Settings → API, ключ `service_role`), выполните `npm run assets:upload`. Скрипт создаст публичный bucket `images` и зальёт логотип, иллюстрации и эмблемы серверов. Затем задайте `ASSETS_BASE_URL=<SUPABASE_URL>/storage/v1/object/public/images`.
4. `npm start` — приложение работает с Supabase (`/api/health` покажет `"db": "postgres"`).

Ключи и пароли остаются только в `.env` (он в `.gitignore`), в репозиторий их не добавляйте.

## База данных
Схема из 18 таблиц (users, servers, organizations, departments, characters, memberships, applications, catalog_categories, catalog_items, properties, transactions, calculations, guide_categories, guides, jobs, events, user_events, site_images). Файлы:
- `db/majestic_hub.db` — база SQLite (создаётся командой `npm run db:init`, используется проектом по умолчанию);
- `db/schema.sql` — DDL-схема SQLite; `db/seed.sql` — данные;
- `db/majestic_hub_mssql.sql` — T-SQL-скрипт для Microsoft SQL Server (SSMS): создаёт базу `majestic_hub`, все таблицы с ограничениями целостности и демонстрационные данные; запускается целиком по F5;
- `supabase/schema.sql`, `supabase/seed.sql` — вариант для PostgreSQL (Supabase).

## Структура
```
src/            сервер (server.js), шаблоны (views.js), БД-слой (db.js), авторизация
db/             SQLite: схема, данные, init.js; T-SQL-скрипт для SSMS
supabase/       схема и данные PostgreSQL
assets/         картинки · scripts/ — загрузка в Supabase · test/ — автотесты
deploy/         docker-compose.yml, nginx, сертификаты (не в git), README.md — репетиция деплоя (работа 18)
docs/seo/       SEO-каркас, скриншоты before/after (работа 70–71)
docs/audit/     аудит Lighthouse / Core Web Vitals (работа 79–80)
docs/PULL_REQUEST.md   как работать с Pull Request (работа 15)
.github/workflows/build.yml   CI: тесты + сборка и публикация образа в GHCR
```

## SEO
Метатеги (`description`, `canonical`, Open Graph), `noindex` для служебных страниц, `/robots.txt`, `/sitemap.xml` (из БД), `X-Robots-Tag` для API — см. `docs/seo/README.md`. Домен задаётся переменной `SITE_URL`.

## Деплой (репетиция)
`cd deploy && docker compose up --build -d` → `https://majestic-hub.localhost`. Подробности — `deploy/README.md`.

## Публикация на GitHub
```bash
git init && git add . && git commit -m "Majestic Hub: вики, каталоги, Supabase, Tailwind"
git branch -M main
git remote add origin https://github.com/<логин>/majestic-hub.git
git push -u origin main
```
## Запуск через Docker
```bash
docker build -t majestic-hub .
docker run -p 3000:3000 -e SESSION_SECRET=любая-длинная-строка majestic-hub
```
Сайт будет доступен на http://localhost:3000 (проверка: `/api/health`). Образ использует демо-базу SQLite, которая создаётся при сборке; для Supabase передайте `-e DATABASE_URL=...`.

Docker-образ публикуется автоматически в GitHub Container Registry при каждом push в `main`, если прошли тесты (см. `.github/workflows/build.yml`):
```bash
docker pull ghcr.io/<логин-в-нижнем-регистре>/majestic-hub:latest
```

## CI/CD
`.github/workflows/build.yml`: триггеры `push` (любая ветка), `pull_request`, `workflow_dispatch` (ручной запуск). Задача `test` выполняет `npm test`; задача `build` после успешных тестов собирает Docker-образ, а публикует его в GHCR только при push в `main`.

Скриншоты к практической работе 64-66 — в папке `Скрины_64-66/`.

## Источник данных
Серверы, категории, статьи, цены, фракции, работы и правила — Majestic Вики (онлайн и цены на 09.10.2026). Пользователи, персонажи, заявки, отделы и учёт — демонстрационные.
