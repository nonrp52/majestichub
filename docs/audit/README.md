# Практическое занятие 20 · SEO, Lighthouse и Core Web Vitals (79-80)

Замеры выполнены 2 декабря 2026 года в Chromium на локальном nginx с HTTPS и PostgreSQL. Lighthouse работал в режиме Navigation с профилем desktop. Для публичных страниц использовано по три запуска в чистом контексте. Вход, регистрация и поиск проверялись без SEO из-за `noindex`. Для закрытых страниц выполнен отдельный замер после входа под демонстрационными аккаунтами. Проверено 19 типов маршрутов, динамические страницы представлены типовыми категориями, статьёй и карточкой организации.

## Повторная проверка после редизайна

3 декабря 2026 года новая [главная](reports/atlas-home.html) и [сравнение серверов](reports/atlas-compare.html) получили 98/100/100/100 по Performance, Accessibility, Best Practices и SEO в одном настольном замере каждая. Главная, сравнение и каталог проверены на ширине 390 px без горизонтальной прокрутки. [Скриншоты новой версии](../../design-reference/README.md).

Ниже сохранены результаты полного аудита предыдущей версии.

## Оценки Lighthouse

В ячейках с тремя запусками приведены все оценки и медиана. Номера в последнем столбце открывают оригинальные HTML-отчёты.

| Маршрут | Режим | Performance | Accessibility | Best Practices | SEO | Отчёты |
| --- | --- | --- | --- | --- | --- | --- |
| `/` | чистый профиль | 98, 98, 98 → **98** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/verified-home-1.html) · [2](reports/verified-home-2.html) · [3](reports/verified-home-3.html) |
| `/guides` | чистый профиль | 98, 98, 98 → **98** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/guides-1.html) · [2](reports/guides-2.html) · [3](reports/guides-3.html) |
| `/category/1` | чистый профиль | 98, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/category-1.html) · [2](reports/category-2.html) · [3](reports/category-3.html) |
| `/posts/sistema-otdelov` | чистый профиль | 98, 98, 98 → **98** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/post-1.html) · [2](reports/post-2.html) · [3](reports/post-3.html) |
| `/search?q=отдел` | чистый профиль · noindex | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | - | [1](reports/search-1.html) · [2](reports/search-2.html) · [3](reports/search-3.html) |
| `/catalog/businesses` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/final-businesses-1.html) · [2](reports/final-businesses-2.html) · [3](reports/final-businesses-3.html) |
| `/catalog/realties` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/final-realties-1.html) · [2](reports/final-realties-2.html) · [3](reports/final-realties-3.html) |
| `/catalog/vehicles` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/final-vehicles-1.html) · [2](reports/final-vehicles-2.html) · [3](reports/final-vehicles-3.html) |
| `/calc` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/calc-1.html) · [2](reports/calc-2.html) · [3](reports/calc-3.html) |
| `/orgs` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/orgs-1.html) · [2](reports/orgs-2.html) · [3](reports/orgs-3.html) |
| `/orgs/frakciya-gov` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/final-org-1.html) · [2](reports/final-org-2.html) · [3](reports/final-org-3.html) |
| `/servers` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/servers-1.html) · [2](reports/servers-2.html) · [3](reports/servers-3.html) |
| `/jobs` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/final-jobs-1.html) · [2](reports/final-jobs-2.html) · [3](reports/final-jobs-3.html) |
| `/events` | чистый профиль | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | [1](reports/verified-events-1.html) · [2](reports/verified-events-2.html) · [3](reports/verified-events-3.html) |
| `/login` | чистый профиль · noindex | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | - | [1](reports/login-1.html) · [2](reports/login-2.html) · [3](reports/login-3.html) |
| `/register` | чистый профиль · noindex | 99, 99, 99 → **99** | 100, 100, 100 → **100** | 100, 100, 100 → **100** | - | [1](reports/register-1.html) · [2](reports/register-2.html) · [3](reports/register-3.html) |
| `/characters` | после входа · noindex | 99 | 100 | 100 | - | [1](reports/final-characters-1.html) |
| `/applications` | после входа · noindex | 99 | 100 | 100 | - | [1](reports/verified-applications-1.html) |
| `/leader` | после входа · noindex | 99 | 100 | 100 | - | [1](reports/final-leader-1.html) |

## Core Web Vitals при взаимодействии

Инструментирование `web-vitals` в одном локальном сеансе без эмуляции медленной сети. Chrome фиксировал реальные события ввода, открытие меню и набор текста. Для каталога проверялись раскрытие меню и достижимость элемента сортировки с клавиатуры. Порог «хорошо» для LCP ≤ 2 500 мс, INP ≤ 200 мс, CLS ≤ 0,1. Эти показатели описывают локальный сеанс. Полевые данные CrUX для локального домена отсутствуют.

| Маршрут | LCP | INP | CLS | Оценка | Снимок |
| --- | ---: | ---: | ---: | --- | --- |
| `/` | 180 мс | 16 мс | 0 | хорошо | [браузер](screenshots/vitals-home.png) |
| `/catalog/businesses` | 36 мс | 16 мс | 0 | хорошо | [браузер](screenshots/vitals-catalog.png) |
| `/calc` | 24 мс | 16 мс | 0 | хорошо | [браузер](screenshots/vitals-calc.png) |
| `/characters` | 56 мс | 16 мс | 0 | хорошо | - |

[Снимок событий взаимодействий](screenshots/interactions.png) и [исходные события Chrome EventTiming](interactions-events.json). Значения LCP из этого сеанса отличаются от замеров Lighthouse с симуляцией сети и процессора.

## Ручные проверки

- [Главная](screenshots/source-home.png) и [статья](screenshots/source-article.png) имеют `title`, description, canonical и Open Graph в исходном HTML. Канонический адрес статьи совпадает с sitemap.
- [robots.txt](screenshots/robots.png) и [sitemap.xml](screenshots/sitemap.png) отвечают с кодом 200. В sitemap присутствуют публичные страницы, служебных адресов в нём нет.
- [Форма входа](screenshots/source-login.png) содержит `noindex`. Гостевые запросы к закрытым страницам перенаправляются. У API есть [заголовок X-Robots-Tag](../../deploy/screenshots/http-headers.png).
- Первый Tab выделяет ссылку [«К содержимому»](screenshots/keyboard.png). На ширине 390 px [главная](screenshots/mobile-home.png) и [каталог](screenshots/mobile-catalog.png) помещаются в область просмотра без горизонтальной прокрутки.

## Проблемы и повторные проверки

| Проблема | Страницы | Влияние | Сложность | Приоритет | Изменение и проверка |
| --- | --- | --- | --- | --- | --- |
| Недостаточный контраст текста и ссылок | Главная | Высокое | Низкая | Высокий | Осветлён текст, тёмный фон кнопок. Accessibility 95 → 100. [До](screenshots/scores-before-home.png) и [после](screenshots/scores-verified-home.png). |
| Белый текст на светло-розовых активных фильтрах | Каталоги | Высокое | Низкая | Высокий | Затемнён фон активных фильтров. Accessibility 92 → 100. [До](screenshots/scores-businesses.png) и [после](screenshots/scores-final-businesses.png). |
| Ссылки внутри абзацев различались цветом | Организация, работы, события | Среднее | Низкая | Высокий | Добавлено подчёркивание. Accessibility до 93, после 100 на повторных замерах. |
| Недостаточный контраст статуса заявки | Мои заявки | Среднее | Низкая | Высокий | Осветлён текст статуса. [Первый замер](reports/final-applications-1.html) - 93, [повторный](reports/verified-applications-1.html) - 100. |
| Canonical у вложенных страниц вёл на URL раздела | Статьи, категории, каталоги, организации | Высокое | Низкая | Высокий | Canonical строится из маршрута. Добавлена проверка в автотестах. |
| Внешняя таблица стилей шрифтов и отдельные запросы на превью нескольких категорий | Главная и гайды | Среднее | Низкая | Средний | Убрана зависимость от Google Fonts, превью выбираются одним SQL-запросом. |

Результат 70-71 [до](../seo/before.png) и [после](../seo/after.png). На исходной главной один запуск Lighthouse дал Performance 83, Accessibility 95, LCP 1,84 с. После изменений медианы составили 98, 100 и 0,87 с. Для исходного проекта использовался локальный HTTP. Повторный замер выполнен через HTTPS с PostgreSQL, поэтому разница описывает сборки целиком.

## Сравнение с открытой вики

PageSpeed Insights [вернул ошибку разрешения адреса](screenshots/pagespeed.png) для официальной вики, в API зафиксирован HTTP 429. Выполнен [отдельный замер Lighthouse](reports/analogue-1.html) для [Majestic Вики](https://wiki.majestic-rp.ru/ru). [Снимок отчёта](screenshots/scores-analogue.png).

| Страница | Performance | Accessibility | Best Practices | SEO | LCP |
| --- | ---: | ---: | ---: | ---: | ---: |
| Majestic Hub, главная, медиана | 98 | 100 | 100 | 100 | 0,87 с |
| Majestic Вики, главная, один запуск | 44 | 85 | 73 | 100 | 4,08 с |

- Обе главные получили 100 по SEO в этом замере.
- LCP открытого сайта выше. На сравнении сказывается сетевая задержка и разный объём содержимого страниц.
- Сопоставление показывает лабораторные показатели выбранных страниц. Для полевых метрик нужны данные реального трафика.

## Границы проверки

Полевые Core Web Vitals локального домена отсутствуют. PageSpeed Insights не предоставил данные открытой страницы в этой сессии, поэтому сравнение опирается на сохранённые отчёты Lighthouse. В аудит вошли типы маршрутов и выборка значений, а также два мобильных экрана шириной 390 px.
