# Репетиция деплоя Majestic Hub (практическая работа 18)

Проект разворачивается на своём компьютере «как на сервере»: продакшен-сборка, контейнеры, nginx, HTTPS и домен `majestic-hub.localhost`. В интернет не публикуется (152-ФЗ: в БД есть данные пользователей).

## Архитектура
```
Браузер ──HTTPS 443──▶ nginx (единственный порт наружу, 127.0.0.1)
 (HTTP 80 → 301 на HTTPS)    │  proxy_pass, X-Forwarded-*
                             ▼
                        app (Node.js 22, :3000, внутри сети Compose)
                             │
                             ▼
              БД: демо-SQLite в образе  ИЛИ  Supabase (PostgreSQL) по DATABASE_URL
```
Вариант архитектуры — «фуллстек-приложение на Node.js (сервер и страницы в одном проекте)»: сервисы `app` и `nginx`.

## Сервисы
| Сервис | Технология | Внутренний порт | Продакшен-сервер |
|---|---|---|---|
| app | Node.js 22, собственный HTTP-сервер (`src/server.js`), Tailwind CSS (собирается на этапе сборки) | 3000 (наружу не открыт) | сам Node.js (`node src/server.js`), запуск от пользователя `node` |
| nginx | nginx 1.30-alpine | 80, 443 (на `127.0.0.1`) | nginx |
| БД | SQLite (демо, внутри образа) / Supabase PostgreSQL | — / внешний | — |

## Переменные окружения и секреты (только имена)
`SESSION_SECRET` (обязательна), `DATABASE_URL` (опционально, Supabase), `ASSETS_BASE_URL`, `SITE_URL`, `PORT`, `NODE_ENV`.
Хранятся в `deploy/.env` (шаблон — `deploy/.env.example`), в репозиторий и в образ не попадают (`.gitignore`, `.dockerignore`). Секреты GitHub Actions: используется только автоматический `GITHUB_TOKEN`.

## Запуск и остановка
```bash
# один раз: локальный сертификат (https://github.com/FiloSottile/mkcert)
mkcert -install
cd deploy/certs
mkcert -cert-file majestic-hub.localhost.pem -key-file majestic-hub.localhost-key.pem majestic-hub.localhost
cd ..
cp .env.example .env            # задайте SESSION_SECRET

docker compose up --build -d    # сборка и запуск
docker compose ps               # оба сервиса Up (app — healthy)
docker compose logs app         # журнал
docker compose down             # остановка
```
Откройте `https://majestic-hub.localhost` (демо-вход: `tony` / `demo1234`). Имя домена должно совпадать в трёх местах: команда `mkcert`, `server_name` и пути `ssl_certificate*` в `nginx/nginx.conf`.

## Скриншоты (сделайте на своём компьютере и сохраните в `deploy/screenshots/`)
- [ ] вывод `docker compose ps`;
- [ ] страница `https://majestic-hub.localhost` с замком в адресной строке;
- [ ] вкладка Network: запрос к `/api/health` и заголовки ответа (видны `X-Robots-Tag: noindex, nofollow`);
- [ ] список контейнеров в Docker Desktop с портами;
- [ ] успешный workflow GitHub Actions (дополнительное задание: публикация образа в GHCR).

## Ошибки и способы устранения
| Ошибка | Причина | Решение |
|---|---|---|
| `SESSION_SECRET: задайте SESSION_SECRET в deploy/.env` | нет файла `deploy/.env` | `cp .env.example .env` и задать значение |
| nginx не стартует: `cannot load certificate` | нет файлов в `deploy/certs` или имя не совпадает | выпустить сертификат `mkcert` с тем же именем, что в `nginx.conf` |
| Браузер: «сертификат не защищён» | не выполнен `mkcert -install` / Firefox | `mkcert -install`, перезапустить Chrome/Edge |
| Страницы без оформления | не собран `public/app.css` | сборка стилей выполняется на этапе 1 Dockerfile; локально — `npm install && npm run build:css` |
| `npm ci` падает в сборке | `package-lock.json` не соответствует `package.json` | в Dockerfile и workflow используется `npm install`; обновите lock-файл командой `npm install` и закоммитьте |
| Изменения кода не видны | образ не пересобран | `docker compose up --build -d` |

## Что изменить для публикации на реальном сервере
Арендовать сервер/облако и зарегистрировать домен; заменить `*.localhost` и mkcert на настоящий сертификат (Let's Encrypt); задать `SITE_URL` реального сайта; секреты хранить в менеджере секретов/CI, а не в файле; БД размещать у российского провайдера и выполнить требования 152-ФЗ; закрыть всё, кроме портов 80/443; настроить доставку образа из GHCR на сервер (CD), мониторинг и резервные копии.
