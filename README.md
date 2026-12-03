# Majestic Hub

Учебная русскоязычная вики по Majestic RP. В проекте есть гайды, игровые серверы, каталоги, фракции, калькулятор бизнеса и REST API.

> Онлайн серверов и цены записаны на дату обновления справочника. Демо-аккаунты предназначены для локальной проверки.

## Возможности

- Поиск по гайдам, каталогу и серверам.
- Каталоги транспорта, недвижимости и бизнеса с фильтрами и сортировкой.
- Сравнение двух серверов по онлайну и дате открытия.
- Гайды, оглавление статей и личные черновики.
- Регистрация, вход, персонажи, заявки во фракции и панель лидера.
- События, профессии, калькулятор окупаемости и REST API.

## Технологии

- Node.js 22.13+ и серверный HTML
- PostgreSQL в Supabase, драйвер node-postgres
- Tailwind CSS 3
- Docker, Docker Compose и nginx
- GitHub Actions, GitHub Container Registry и node:test

## Локальный запуск

1. Установи Node.js 22.13+ и открой свой проект Supabase.
2. В меню **Connect** скопируй строку PostgreSQL **Session pooler** на порту 5432.
3. Создай `.env` в корне проекта.

   ```powershell
   Copy-Item .env.example .env
   notepad .env
   ```

4. Заполни `DATABASE_URL` и задай случайный `SESSION_SECRET`. При первоначальной настройке используй подключение с правами на создание схемы. Для готовой схемы можно использовать отдельную роль приложения.
5. Если схема ещё не создана, выполни подготовку базы. Для ранее импортированной базы достаточно установить зависимости и запустить сайт.

   ```powershell
   npm ci
   npm run db:setup
   npm start
   ```

6. Открой [http://localhost:3000](http://localhost:3000). Маршрут `/api/health` должен вернуть `status: ok` и `db: postgres`.

Файл `.env` хранится локально. Строка PostgreSQL используется только на сервере.

## Команды проекта

| Команда | Действие |
| --- | --- |
| `npm start` | Собирает CSS и запускает сервер |
| `npm run dev` | Собирает CSS и запускает сервер с автоперезапуском |
| `npm run build:css` | Собирает CSS |
| `npm run watch:css` | Пересобирает CSS при изменениях |
| `npm run db:setup` | Создаёт схему и загружает демонстрационные данные |
| `npm test` | Запускает тесты на отдельной базе PostgreSQL из `TEST_DATABASE_URL` |

## Запуск через Docker

Убедись, что Docker запущен, схема уже создана, а `.env` содержит параметры Supabase.

```powershell
docker build -t majestic-hub:local .
docker run --rm --name majestic-hub --env-file .env -e HOST=0.0.0.0 -p 127.0.0.1:3000:3000 -d majestic-hub:local
docker logs majestic-hub
```

Открой [http://localhost:3000](http://localhost:3000). Остановить контейнер можно командой `docker stop majestic-hub`. Для учебной репетиции с nginx, HTTPS и отдельным контейнером PostgreSQL смотри [инструкцию по деплою](deploy/README.md).

## GitHub Actions и GHCR

Workflow [ci.yml](.github/workflows/ci.yml) запускается при push и pull request. Он проверяет код на отдельной базе PostgreSQL, запускает проверку Docker Compose и HTTPS и собирает образ. После успешного прогона ветки `main` образ публикуется с тегами `latest` и SHA коммита.

```powershell
docker pull ghcr.io/nonrp52/majestichub:latest
```

Результаты доступны во вкладке [Actions](https://github.com/nonrp52/majestichub/actions).

## Структура проекта

```text
.github/workflows/ci.yml   CI и публикация Docker-образа
assets/                   логотип и эмблемы серверов
db/                       ER-диаграмма и драйвер PostgreSQL
supabase/                 SQL-схема, демонстрационные данные и миграция
design-reference/         карта экранов
deploy/                   Docker Compose, nginx и HTTPS
docs/                     отчёты по CI, SEO и Lighthouse
public/                   статические ресурсы
screenshots/              скриншоты интерфейса
scripts/setup-db.js       настройка PostgreSQL
src/                      серверные шаблоны, авторизация и Tailwind CSS
tests/                    автоматические тесты
Dockerfile
package.json
server.js                 маршруты HTML и REST API
```

## Ограничения

- Используй данные справочника с учётом даты обновления.
- Демо-аккаунты предназначены для учебного окружения. Перед публичным запуском замени их и установи уникальный секрет сессии.
- Реальному сайту нужна рабочая сетевая связь с PostgreSQL. GitHub хранит код и образ приложения.
