# Практическое занятие 18 · Репетиция деплоя Majestic Hub

## Архитектура

```mermaid
flowchart LR
  Browser["Браузер · loopback"] -->|"HTTP 80 → HTTPS 443"| Nginx["nginx"]
  Nginx -->|"HTTP 3000 · сеть Compose"| App["Node.js · сервер и HTML"]
  App -->|"TCP 5432 · сеть Compose"| DB[("PostgreSQL · постоянный том")]
  Migrate["Одноразовый запуск миграции"] --> DB
```

Compose ждёт готовности PostgreSQL, завершения миграции и ответа приложения на проверку доступности. Порты nginx опубликованы только на `127.0.0.1`. Проект разворачивается локально.

## Запуск в PowerShell

В каталоге `deploy`, при запущенном Docker Desktop и установленном [mkcert](https://github.com/FiloSottile/mkcert):

```powershell
if (!(Test-Path .env)) {
  $sessionSecret = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLower()
  $postgresPassword = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(24)).ToLower()
  "SESSION_SECRET=$sessionSecret", "POSTGRES_PASSWORD=$postgresPassword" |
    Set-Content -Encoding ascii .env
}
mkcert -install
mkcert -cert-file certs/majestic-hub.localhost.pem -key-file certs/majestic-hub.localhost-key.pem majestic-hub.localhost
docker compose up --build -d
docker compose ps -a
curl.exe -I http://majestic-hub.localhost/
curl.exe -i https://majestic-hub.localhost/api/health
```

Для приведённого генератора секретов используйте PowerShell 7. В Windows PowerShell 5.1 можно создать `.env` из `.env.example` и указать две случайные hex-строки. Для проверки откройте `https://majestic-hub.localhost`. Демо-вход `tony / demo1234`. Остановить сервисы можно через `docker compose down`, данные БД останутся в томе. Файлы `.env` и сертификаты исключены из Git.

Чтобы проверить опубликованный в GHCR образ, присвойте `MAJESTIC_IMAGE` имя образа и используйте `docker compose pull app migrate`, затем `docker compose up --no-build -d`.

## Фактическая проверка

В [прогоне GitHub Actions для Pull Request №1](https://github.com/nonrp52/majestichub/actions/runs/46881783702) Docker Compose поднял nginx, Node.js и PostgreSQL. Приложение и БД получили статус healthy, миграция завершилась с кодом 0. Сертификат проверен по локальному CA, HTTP перенаправлен на HTTPS с кодом 301, API вернул 200 и `db=postgres`. Приложены [вывод Compose](ci-evidence/compose.txt), [заголовки HTTPS](ci-evidence/https-headers.txt) и [снимок результатов](ci-evidence/compose-and-https.png).

2 декабря 2026 года `docker compose config --quiet` подтвердил конфигурацию. Docker Desktop аварийно завершался при старте, Docker Engine не отвечал. Проверка контейнеров выполнена на runner GitHub Actions.

Тот же сценарий проверен локально на nginx 1.30.8 и PostgreSQL 18.6 в Windows. Для проверки использованы порты 8093 и 8449. Подтверждены HTTP → HTTPS (301), TLS 1.3 с проверкой локального CA, API (200, `db=postgres`, `X-Robots-Tag`) и sitemap с правильным доменом. Результаты представлены в [выводе проверки](verification.txt), на [снимке сайта](screenshots/https-local.png) и в [заголовках API](screenshots/http-headers.png). Скриншоты работающих контейнеров относятся к запуску с доступным Docker Engine.
