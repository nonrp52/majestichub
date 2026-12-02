# SEO-каркас проекта (практическая работа 70–71)

Проект — серверно-рендеримое приложение на Node.js: HTML формирует сервер, поэтому метатеги видны роботу в исходном коде (`Ctrl+U`).

## Что сделано
| Пункт чек-листа | Реализация | Где |
|---|---|---|
| `lang`, `charset`, `viewport` | `<html lang="ru">`, `<meta charset>`, `<meta name="viewport">` | `src/views.js` (`layout`) |
| Уникальные `title` и `description` | `title` каждой страницы + `description` для всех публичных маршрутов; у статей — из поля `summary` | `src/server.js` |
| `canonical` и Open Graph | `rel="canonical"`, `og:title/type/url/image/image:alt/description/site_name` | `src/views.js` |
| Один `<h1>`, уровни без пропусков | h1 → h2 → h3; карточки категорий на `/guides`, блоки `/calc`, `/orgs/:slug`, `/characters` переведены с h3 на h2 | `src/server.js` |
| Размеры картинок | `width`/`height` у логотипа и эмблем серверов (против сдвига макета, CLS) | `src/views.js`, `src/server.js` |
| `noindex` | `/login`, `/register`, `/search`, страницы 404 | `layout`, `render` |
| `robots.txt` | `/robots.txt` — динамический маршрут: закрыты `/api/`, `/applications`, `/leader`, `/characters`; есть строка `Sitemap:` | `src/server.js` |
| `sitemap.xml` | `/sitemap.xml` формируется из БД: главные разделы, каталоги, категории, организации и все опубликованные статьи, адреса абсолютные, `lastmod` из `published_at` | `src/server.js` |
| `X-Robots-Tag` для API | `noindex, nofollow` для всех ответов `/api/*` (в приложении и в nginx) | `src/server.js`, `deploy/nginx/nginx.conf` |

Домен берётся из переменной `SITE_URL` (по умолчанию `https://example.com`, как в лекции; для репетиции деплоя — `https://majestic-hub.localhost`).

Важное правило: страницы с `noindex` (`/login`, `/register`, `/search`) **не** закрыты в `robots.txt` — иначе робот не скачает страницу и не увидит метатег. В `robots.txt` закрыты только API и разделы, требующие входа.
Автотесты этих пунктов — в `test/smoke.test.js` (`npm test`).

## Замеры Lighthouse (сделайте сами — это скриншоты из браузера)
Запускайте **не `npm run dev`**, а как на сервере: `docker compose -f deploy/docker-compose.yml up --build -d` (адрес `https://majestic-hub.localhost`) или `npm start` (`http://localhost:3000`). Окно инкогнито → F12 → Lighthouse → Mode: Navigation, Device: Desktop.

1. **До:** переключитесь на коммит до SEO-правок (`git stash` или ветка `main` до слияния), замерьте главную страницу, скриншот блока SEO → `docs/seo/before.png`.
2. **После:** на ветке с правками повторите замер с теми же настройками → `docs/seo/after.png`.
3. Если какие-то проверки SEO не пройдены — допишите ниже, какие и почему.

### Не исправлено / замечания
- Шрифт Montserrat подключается с Google Fonts (сторонний сервер). Для продакшена файлы шрифта лучше положить в проект и подключить через `@font-face` с `font-display: swap`.
- Пока нет реального домена, в `canonical`, `og:url` и `sitemap.xml` подставляется `https://example.com` (задаётся `SITE_URL`).
