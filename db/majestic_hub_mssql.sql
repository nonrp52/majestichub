/*
  Majestic Hub — скрипт создания базы данных для Microsoft SQL Server (SSMS).
  Запуск: открыть в SSMS и выполнить целиком (F5). Скрипт создаёт базу majestic_hub,
  18 таблиц с ограничениями целостности и демонстрационные данные.
  Сгенерирован из db/schema.sql (SQLite) и db/seed.sql; данные идентичны SQLite-версии.

  Отличия от SQLite-схемы:
    INTEGER PRIMARY KEY AUTOINCREMENT -> INT IDENTITY(1,1); TEXT -> NVARCHAR; даты -> DATE / DATETIME2;
    флаги 0/1 -> BIT; datetime('now') -> SYSDATETIME().
    SQL Server запрещает несколько каскадных путей удаления, поэтому ON DELETE SET NULL и RESTRICT заменены
    на NO ACTION (поведение по умолчанию): удаление пользователя, у которого есть статьи, события или
    организация, нужно предварять обнулением ссылок. Каскадное удаление (CASCADE) сохранено там, где оно однозначно.
  Пароль всех демо-пользователей: demo1234 (в таблице хранится хеш scrypt).
*/
USE master;
GO
IF DB_ID(N'majestic_hub') IS NOT NULL
BEGIN
  ALTER DATABASE majestic_hub SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
  DROP DATABASE majestic_hub;
END
GO
CREATE DATABASE majestic_hub COLLATE Cyrillic_General_CI_AS;
GO
USE majestic_hub;
GO

CREATE TABLE dbo.users (
  id            INT IDENTITY(1,1) PRIMARY KEY,
  username      NVARCHAR(300) NOT NULL UNIQUE,
  email         NVARCHAR(300) NOT NULL UNIQUE,
  password_hash NVARCHAR(200) NOT NULL,
  role          NVARCHAR(300) NOT NULL DEFAULT 'player'
                CHECK (role IN (N'player',N'leader',N'moderator',N'admin')),
  created_at    DATETIME2(0) NOT NULL DEFAULT (SYSDATETIME())
);

CREATE TABLE dbo.servers (                       -- игровые серверы проекта
  id         INT IDENTITY(1,1) PRIMARY KEY,
  name       NVARCHAR(300) NOT NULL UNIQUE,
  online     INT NOT NULL DEFAULT 0 CHECK (online >= 0),
  opened_at  DATE,
  icon_path  NVARCHAR(500),                          -- путь к картинке в хранилище (Supabase Storage)
  updated_at DATE NOT NULL DEFAULT (CAST(SYSDATETIME() AS DATE))
);

CREATE TABLE dbo.site_images (                   -- картинки сайта в хранилище: логотип, иллюстрации
  [key]  NVARCHAR(300) PRIMARY KEY,
  path NVARCHAR(500) NOT NULL,
  alt  NVARCHAR(300) NOT NULL DEFAULT ''
);

CREATE TABLE dbo.organizations (                 -- государственные фракции
  id            INT IDENTITY(1,1) PRIMARY KEY,
  slug          NVARCHAR(300) NOT NULL UNIQUE,
  short_name    NVARCHAR(300) NOT NULL UNIQUE,
  name          NVARCHAR(300) NOT NULL,
  type          NVARCHAR(300) NOT NULL CHECK (type IN (N'Госструктура',N'Деловая',N'Медицина',N'Другое')),
  description   NVARCHAR(MAX) NOT NULL,
  requirements  NVARCHAR(MAX) NOT NULL,
  is_recruiting BIT NOT NULL DEFAULT 1 CHECK (is_recruiting IN (0,1)),
  requires_certs BIT NOT NULL DEFAULT 1 CHECK (requires_certs IN (0,1)),
  leader_id     INT REFERENCES dbo.users(id),
  source_url    NVARCHAR(500)
);

CREATE TABLE dbo.departments (                   -- отделы внутри организации
  id              INT IDENTITY(1,1) PRIMARY KEY,
  organization_id INT NOT NULL REFERENCES dbo.organizations(id) ON DELETE CASCADE,
  name            NVARCHAR(300) NOT NULL,
  UNIQUE (organization_id, name)
);

CREATE TABLE dbo.characters (
  id                 INT IDENTITY(1,1) PRIMARY KEY,
  user_id            INT NOT NULL REFERENCES dbo.users(id) ON DELETE CASCADE,
  server_id          INT NOT NULL REFERENCES dbo.servers(id),
  name               NVARCHAR(300) NOT NULL,
  age                INT NOT NULL CHECK (age BETWEEN 18 AND 90),
  level              INT NOT NULL DEFAULT 1 CHECK (level >= 1),
  bio                NVARCHAR(MAX),
  has_physical_cert  BIT NOT NULL DEFAULT 0 CHECK (has_physical_cert IN (0,1)),
  has_mental_cert    BIT NOT NULL DEFAULT 0 CHECK (has_mental_cert IN (0,1)),
  UNIQUE (user_id, name)
);

CREATE TABLE dbo.memberships (                   -- членство персонажа в организации и отделе
  id              INT IDENTITY(1,1) PRIMARY KEY,
  character_id    INT NOT NULL UNIQUE REFERENCES dbo.characters(id) ON DELETE CASCADE,
  organization_id INT NOT NULL REFERENCES dbo.organizations(id) ON DELETE CASCADE,
  department_id   INT REFERENCES dbo.departments(id),
  assign_comment  NVARCHAR(300),
  assigned_by     INT REFERENCES dbo.users(id),
  joined_at       DATE NOT NULL DEFAULT (CAST(SYSDATETIME() AS DATE))
);

CREATE TABLE dbo.applications (
  id              INT IDENTITY(1,1) PRIMARY KEY,
  character_id    INT NOT NULL REFERENCES dbo.characters(id) ON DELETE CASCADE,
  organization_id INT NOT NULL REFERENCES dbo.organizations(id) ON DELETE CASCADE,
  message         NVARCHAR(MAX) NOT NULL,
  status          NVARCHAR(300) NOT NULL DEFAULT 'pending'
                  CHECK (status IN (N'pending',N'accepted',N'rejected',N'revision')),
  created_at      DATETIME2(0) NOT NULL DEFAULT (SYSDATETIME()),
  decided_at      DATETIME2(0),
  UNIQUE (character_id, organization_id)
);

CREATE TABLE dbo.catalog_categories (
  id   INT IDENTITY(1,1) PRIMARY KEY,
  slug NVARCHAR(300) NOT NULL UNIQUE,
  name NVARCHAR(300) NOT NULL UNIQUE
);

CREATE TABLE dbo.catalog_items (
  id               INT IDENTITY(1,1) PRIMARY KEY,
  category_id      INT NOT NULL REFERENCES dbo.catalog_categories(id),
  name             NVARCHAR(300) NOT NULL,
  subtype          NVARCHAR(300) NOT NULL,              -- тип бизнеса или класс транспорта
  price            INT NOT NULL CHECK (price > 0),   -- государственная стоимость
  details          NVARCHAR(MAX),
  price_updated_at DATE NOT NULL DEFAULT (CAST(SYSDATETIME() AS DATE)),
  UNIQUE (category_id, name)
);

CREATE TABLE dbo.properties (
  id             INT IDENTITY(1,1) PRIMARY KEY,
  character_id   INT NOT NULL REFERENCES dbo.characters(id) ON DELETE CASCADE,
  item_id        INT NOT NULL REFERENCES dbo.catalog_items(id),
  purchase_price INT NOT NULL CHECK (purchase_price > 0),
  purchased_at   DATE NOT NULL DEFAULT (CAST(SYSDATETIME() AS DATE))
);

CREATE TABLE dbo.transactions (
  id           INT IDENTITY(1,1) PRIMARY KEY,
  character_id INT NOT NULL REFERENCES dbo.characters(id) ON DELETE CASCADE,
  kind         NVARCHAR(300) NOT NULL CHECK (kind IN (N'income',N'expense')),
  amount       INT NOT NULL CHECK (amount > 0),
  note         NVARCHAR(MAX),
  created_at   DATETIME2(0) NOT NULL DEFAULT (SYSDATETIME())
);

CREATE TABLE dbo.calculations (
  id              INT IDENTITY(1,1) PRIMARY KEY,
  user_id         INT NOT NULL REFERENCES dbo.users(id) ON DELETE CASCADE,
  item_id         INT REFERENCES dbo.catalog_items(id),
  investment      INT NOT NULL CHECK (investment > 0),
  income_per_day  INT NOT NULL CHECK (income_per_day >= 0),
  expense_per_day INT NOT NULL CHECK (expense_per_day >= 0),
  payback_days    INT NOT NULL CHECK (payback_days > 0),
  created_at      DATETIME2(0) NOT NULL DEFAULT (SYSDATETIME())
);

CREATE TABLE dbo.guide_categories (              -- категории вики
  id         INT IDENTITY(1,1) PRIMARY KEY,
  emoji      NVARCHAR(300) NOT NULL,
  name       NVARCHAR(300) NOT NULL UNIQUE,
  subtitle   NVARCHAR(300) NOT NULL,
  sort_order INT NOT NULL DEFAULT 0
);

CREATE TABLE dbo.guides (                        -- статьи вики
  id              INT IDENTITY(1,1) PRIMARY KEY,
  slug            NVARCHAR(300) NOT NULL UNIQUE,
  category_id     INT NOT NULL REFERENCES dbo.guide_categories(id),
  author_id       INT REFERENCES dbo.users(id),
  title           NVARCHAR(300) NOT NULL,
  summary         NVARCHAR(MAX),
  body            NVARCHAR(MAX) NOT NULL,
  badge           NVARCHAR(300) CHECK (badge IN (N'Новое',N'Обновлено')),
  views           INT NOT NULL DEFAULT 0 CHECK (views >= 0),
  likes           INT NOT NULL DEFAULT 0 CHECK (likes >= 0),
  reading_minutes INT NOT NULL DEFAULT 1 CHECK (reading_minutes >= 1),
  published_at    DATE,
  source_url      NVARCHAR(500),
  status          NVARCHAR(300) NOT NULL DEFAULT N'published' CHECK (status IN (N'draft',N'published')),
  sort_order      INT NOT NULL DEFAULT 0
);

CREATE TABLE dbo.jobs (                          -- работы и условия доступа
  id           INT IDENTITY(1,1) PRIMARY KEY,
  name         NVARCHAR(300) NOT NULL UNIQUE,
  min_level    INT NOT NULL CHECK (min_level >= 1),
  prerequisite NVARCHAR(500),                        -- работы, 2 ранг которых заменяет уровень
  is_legal     BIT NOT NULL CHECK (is_legal IN (0,1)),
  guide_slug   NVARCHAR(300)
);

CREATE TABLE dbo.events (                        -- тематические события и механики
  id           INT IDENTITY(1,1) PRIMARY KEY,
  title        NVARCHAR(300) NOT NULL UNIQUE,
  kind         NVARCHAR(300) NOT NULL CHECK (kind IN (N'thematic',N'war',N'update',N'event')),
  period_label NVARCHAR(300) NOT NULL,
  description  NVARCHAR(MAX),
  guide_id     INT REFERENCES dbo.guides(id),
  created_by   INT REFERENCES dbo.users(id)
);

CREATE TABLE dbo.user_events (                   -- события, за которыми следит игрок (связь M:N)
  user_id  INT NOT NULL REFERENCES dbo.users(id)  ON DELETE CASCADE,
  event_id INT NOT NULL REFERENCES dbo.events(id) ON DELETE CASCADE,
  PRIMARY KEY (user_id, event_id)
);

CREATE INDEX idx_characters_user   ON dbo.characters(user_id);
CREATE INDEX idx_items_category    ON dbo.catalog_items(category_id, subtype);
CREATE INDEX idx_applications_org  ON dbo.applications(organization_id, status);
CREATE INDEX idx_guides_category   ON dbo.guides(category_id, sort_order);
CREATE INDEX idx_departments_org   ON dbo.departments(organization_id);
CREATE INDEX idx_memberships_org   ON dbo.memberships(organization_id);
GO

-- ===== Данные =====
-- users: 6 строк
SET IDENTITY_INSERT dbo.users ON;
INSERT INTO dbo.users ([id],[username],[email],[password_hash],[role],[created_at]) VALUES
  (1,N'admin',N'admin@majestic-hub.local',N'fffbf14147357fbaa4abb2b7e86d9046:91bebedfa4f6aac33b9a19372ba29cc3aedeaf4beffdccf0b1a115f77adc8b98',N'admin',N'2026-12-02 11:05:48'),
  (2,N'moder',N'moder@majestic-hub.local',N'fffbf14147357fbaa4abb2b7e86d9046:91bebedfa4f6aac33b9a19372ba29cc3aedeaf4beffdccf0b1a115f77adc8b98',N'moderator',N'2026-12-02 11:05:48'),
  (3,N'viktoria',N'viktoria@majestic-hub.local',N'fffbf14147357fbaa4abb2b7e86d9046:91bebedfa4f6aac33b9a19372ba29cc3aedeaf4beffdccf0b1a115f77adc8b98',N'leader',N'2026-12-02 11:05:48'),
  (4,N'tony',N'tony@majestic-hub.local',N'fffbf14147357fbaa4abb2b7e86d9046:91bebedfa4f6aac33b9a19372ba29cc3aedeaf4beffdccf0b1a115f77adc8b98',N'player',N'2026-12-02 11:05:48'),
  (5,N'dmitry',N'dmitry@majestic-hub.local',N'fffbf14147357fbaa4abb2b7e86d9046:91bebedfa4f6aac33b9a19372ba29cc3aedeaf4beffdccf0b1a115f77adc8b98',N'player',N'2026-12-02 11:05:48'),
  (6,N'alina',N'alina@majestic-hub.local',N'fffbf14147357fbaa4abb2b7e86d9046:91bebedfa4f6aac33b9a19372ba29cc3aedeaf4beffdccf0b1a115f77adc8b98',N'player',N'2026-12-02 11:05:48');
SET IDENTITY_INSERT dbo.users OFF;

-- servers: 20 строк
SET IDENTITY_INSERT dbo.servers ON;
INSERT INTO dbo.servers ([id],[name],[online],[opened_at],[icon_path],[updated_at]) VALUES
  (1,N'MCL',10,NULL,N'servers/mcl.svg',N'2026-10-09'),
  (2,N'New York',875,N'2019-12-28',N'servers/new-york.svg',N'2026-10-09'),
  (3,N'Washington',710,N'2024-03-08',N'servers/washington.svg',N'2026-10-09'),
  (4,N'Dallas',739,N'2024-06-11',N'servers/dallas.svg',N'2026-10-09'),
  (5,N'Boston',915,N'2024-08-16',N'servers/boston.svg',N'2026-10-09'),
  (6,N'Houston',576,N'2024-12-13',N'servers/houston.svg',N'2026-10-09'),
  (7,N'Seattle',637,N'2025-01-31',N'servers/seattle.svg',N'2026-10-09'),
  (8,N'Phoenix',1969,N'2025-06-12',N'servers/phoenix.svg',N'2026-10-09'),
  (9,N'Denver',690,N'2025-10-24',N'servers/denver.svg',N'2026-10-09'),
  (10,N'Portland',1773,N'2025-12-19',N'servers/portland.svg',N'2026-10-09'),
  (11,N'Orlando',2383,N'2026-03-14',N'servers/orlando.svg',N'2026-10-09'),
  (12,N'Memphis',3419,N'2026-06-11',N'servers/memphis.svg',N'2026-10-09'),
  (13,N'Detroit',979,N'2020-05-15',N'servers/detroit.svg',N'2026-10-09'),
  (14,N'Chicago',840,N'2020-05-27',N'servers/chicago.svg',N'2026-10-09'),
  (15,N'San Francisco',1011,N'2020-07-03',N'servers/san-francisco.svg',N'2026-10-09'),
  (16,N'Atlanta',849,N'2021-11-05',N'servers/atlanta.svg',N'2026-10-09'),
  (17,N'San Diego',911,N'2021-11-14',N'servers/san-diego.svg',N'2026-10-09'),
  (18,N'Los Angeles',985,N'2022-12-28',N'servers/los-angeles.svg',N'2026-10-09'),
  (19,N'Miami',754,N'2023-06-17',N'servers/miami.svg',N'2026-10-09'),
  (20,N'Las Vegas',726,N'2023-12-09',N'servers/las-vegas.svg',N'2026-10-09');
SET IDENTITY_INSERT dbo.servers OFF;

-- site_images: 3 строк
INSERT INTO dbo.site_images ([key],[path],[alt]) VALUES
  (N'logo',N'site/logo.png',N'Majestic'),
  (N'hero-left',N'site/hero-left.svg',N''),
  (N'hero-right',N'site/hero-right.svg',N'');

-- organizations: 7 строк
SET IDENTITY_INSERT dbo.organizations ON;
INSERT INTO dbo.organizations ([id],[slug],[short_name],[name],[type],[description],[requirements],[is_recruiting],[requires_certs],[leader_id],[source_url]) VALUES
  (1,N'frakciya-sang',N'SANG',N'Фракция SANG (Армия)',N'Госструктура',N'Государственная фракция: армия.',N'Медицинские справки о физическом (2 500 $) и психическом (5 000 $) здоровье, выданные EMS; после вступления сотрудник обязан состоять в отделе (п. 1.22.2 правил государственных организаций).',1,1,3,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-sang'),
  (2,N'frakciya-lspd',N'LSPD',N'Фракция LSPD (Полиция)',N'Госструктура',N'Государственная фракция: полиция Лос-Сантоса.',N'Медицинские справки о физическом (2 500 $) и психическом (5 000 $) здоровье, выданные EMS; после вступления сотрудник обязан состоять в отделе (п. 1.22.2 правил государственных организаций).',1,1,3,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-lspd'),
  (3,N'frakciya-lscsd',N'LSCSD',N'Фракция LSCSD (Шерифы)',N'Госструктура',N'Государственная фракция: шерифский департамент.',N'Медицинские справки о физическом (2 500 $) и психическом (5 000 $) здоровье, выданные EMS; после вступления сотрудник обязан состоять в отделе (п. 1.22.2 правил государственных организаций).',1,1,3,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-lscsd'),
  (4,N'frakciya-fib',N'FIB',N'Фракция FIB (ФБР)',N'Госструктура',N'Государственная фракция: федеральное бюро расследований.',N'Медицинские справки о физическом (2 500 $) и психическом (5 000 $) здоровье, выданные EMS; после вступления сотрудник обязан состоять в отделе (п. 1.22.2 правил государственных организаций).',1,1,3,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-fib'),
  (5,N'frakciya-gov',N'GOV',N'Фракция GOV (Правительство)',N'Госструктура',N'Государственная фракция: правительство.',N'Медицинские справки о физическом (2 500 $) и психическом (5 000 $) здоровье, выданные EMS; после вступления сотрудник обязан состоять в отделе (п. 1.22.2 правил государственных организаций).',1,1,3,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-gov'),
  (6,N'frakciya-ems',N'EMS',N'Фракция EMS (Медслужба)',N'Медицина',N'Медицинская спасательная служба: помощь в больницах Лос-Сантоса, Палето-Бэй и Сэнди-Шорса, реанимация на вызовах, выдача медицинских справок.',N'Медицинские справки о физическом (2 500 $) и психическом (5 000 $) здоровье, выданные EMS; после вступления сотрудник обязан состоять в отделе (п. 1.22.2 правил государственных организаций).',1,0,3,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-ems'),
  (7,N'frakciya-wn',N'WN',N'Фракция WN (Новостное агентство)',N'Госструктура',N'Государственная фракция: новостное агентство.',N'Медицинские справки о физическом (2 500 $) и психическом (5 000 $) здоровье, выданные EMS; после вступления сотрудник обязан состоять в отделе (п. 1.22.2 правил государственных организаций).',0,0,NULL,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-wn');
SET IDENTITY_INSERT dbo.organizations OFF;

-- departments: 5 строк
SET IDENTITY_INSERT dbo.departments ON;
INSERT INTO dbo.departments ([id],[organization_id],[name]) VALUES
  (1,6,N'Хирургия'),
  (2,6,N'Терапия'),
  (3,6,N'Скорая помощь'),
  (4,2,N'Патрульная служба'),
  (5,2,N'Детективы');
SET IDENTITY_INSERT dbo.departments OFF;

-- characters: 5 строк
SET IDENTITY_INSERT dbo.characters ON;
INSERT INTO dbo.characters ([id],[user_id],[server_id],[name],[age],[level],[bio],[has_physical_cert],[has_mental_cert]) VALUES
  (1,4,18,N'Тони Рейес',27,7,N'Бывший механик, мечтает открыть автомастерскую.',1,1),
  (2,4,18,N'Лиа Морган',24,3,N'Недавно переехала в город, ищет работу.',1,0),
  (3,5,12,N'Дмитрий Волков',29,5,N'Предприниматель, считает каждый доллар.',1,1),
  (4,6,11,N'Алина Грей',22,2,N'Начинающий стример и актриса.',0,0),
  (5,3,18,N'Виктория Сноу',31,9,N'Старший врач, руководит набором в EMS.',1,1);
SET IDENTITY_INSERT dbo.characters OFF;

-- memberships: 1 строк
SET IDENTITY_INSERT dbo.memberships ON;
INSERT INTO dbo.memberships ([id],[character_id],[organization_id],[department_id],[assign_comment],[assigned_by],[joined_at]) VALUES
  (1,5,6,1,N'Старший врач, назначена при создании отдела',1,N'2026-12-02');
SET IDENTITY_INSERT dbo.memberships OFF;

-- applications: 3 строк
SET IDENTITY_INSERT dbo.applications ON;
INSERT INTO dbo.applications ([id],[character_id],[organization_id],[message],[status],[created_at],[decided_at]) VALUES
  (1,2,6,N'Хочу стать врачом, получила справку о физическом здоровье.',N'pending',N'2026-12-02 11:05:48',NULL),
  (2,1,6,N'Есть обе справки, готов пройти собеседование.',N'pending',N'2026-12-02 11:05:48',NULL),
  (3,3,2,N'Интересует служба в полиции.',N'rejected',N'2026-12-02 11:05:48',N'2026-12-01 11:05:48');
SET IDENTITY_INSERT dbo.applications OFF;

-- catalog_categories: 3 строк
SET IDENTITY_INSERT dbo.catalog_categories ON;
INSERT INTO dbo.catalog_categories ([id],[slug],[name]) VALUES
  (1,N'businesses',N'Бизнесы'),
  (2,N'realties',N'Недвижимость'),
  (3,N'vehicles',N'Транспорт');
SET IDENTITY_INSERT dbo.catalog_categories OFF;

-- catalog_items: 72 строк
SET IDENTITY_INSERT dbo.catalog_items ON;
INSERT INTO dbo.catalog_items ([id],[category_id],[name],[subtype],[price],[details],[price_updated_at]) VALUES
  (1,1,N'Магазин 24/7 #22',N'Магазин 24/7',1200000,N'Бизнес',N'2026-10-09'),
  (2,1,N'Магазин 24/7 #21',N'Магазин 24/7',1000000,N'Бизнес',N'2026-10-09'),
  (3,1,N'Магазин 24/7 #20',N'Магазин 24/7',1750000,N'Бизнес',N'2026-10-09'),
  (4,1,N'Магазин 24/7 #19',N'Магазин 24/7',1250000,N'Бизнес',N'2026-10-09'),
  (5,1,N'Магазин 24/7 #18',N'Магазин 24/7',1500000,N'Бизнес',N'2026-10-09'),
  (6,1,N'Магазин 24/7 #17',N'Магазин 24/7',2250000,N'Бизнес',N'2026-10-09'),
  (7,1,N'Магазин 24/7 #16',N'Магазин 24/7',1000000,N'Бизнес',N'2026-10-09'),
  (8,1,N'Магазин 24/7 #15',N'Магазин 24/7',750000,N'Бизнес',N'2026-10-09'),
  (9,1,N'Заправка #28',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (10,1,N'Заправка #27',N'Заправка',600000,N'Бизнес',N'2026-10-09'),
  (11,1,N'Заправка #26',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (12,1,N'Заправка #25',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (13,1,N'Заправка #24',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (14,1,N'Заправка #23',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (15,1,N'Заправка #22',N'Заправка',600000,N'Бизнес',N'2026-10-09'),
  (16,1,N'Заправка #21',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (17,1,N'Заправка #20',N'Заправка',750000,N'Бизнес',N'2026-10-09'),
  (18,1,N'Заправка #19',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (19,1,N'Заправка #18',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (20,1,N'Заправка #17',N'Заправка',500000,N'Бизнес',N'2026-10-09'),
  (21,1,N'Заправка #16',N'Заправка',800000,N'Бизнес',N'2026-10-09'),
  (22,1,N'Банкомат #90',N'Банкомат',3000000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (23,1,N'Банкомат #89',N'Банкомат',2000000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (24,1,N'Банкомат #88',N'Банкомат',400000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (25,1,N'Банкомат #87',N'Банкомат',400000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (26,1,N'Банкомат #86',N'Банкомат',500000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (27,1,N'Банкомат #85',N'Банкомат',500000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (28,1,N'Банкомат #84',N'Банкомат',1500000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (29,1,N'Банкомат #83',N'Банкомат',1500000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (30,1,N'Банкомат #82',N'Банкомат',3500000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (31,1,N'Банкомат #81',N'Банкомат',4000000,N'Банкомат не считается бизнесом и не занимает лимит аккаунта',N'2026-10-09'),
  (32,2,N'Дом #1556',N'Дом',24000000,N'Жильцов: 15 · гаражных мест: 30',N'2026-10-09'),
  (33,2,N'Дом #1555',N'Дом',24000000,N'Жильцов: 15 · гаражных мест: 30',N'2026-10-09'),
  (34,2,N'Дом #1554',N'Дом',9500000,N'Жильцов: 15 · гаражных мест: 15',N'2026-10-09'),
  (35,2,N'Дом #1553',N'Дом',800000,N'Жильцов: 10 · гаражных мест: 10',N'2026-10-09'),
  (36,2,N'Дом #1552',N'Дом',6000000,N'Жильцов: 10 · гаражных мест: 10',N'2026-10-09'),
  (37,2,N'Дом #1551',N'Дом',240000,N'Жильцов: 3 · гаражных мест: 4',N'2026-10-09'),
  (38,2,N'Дом #1550',N'Дом',1600000,N'Жильцов: 8 · гаражных мест: 8',N'2026-10-09'),
  (39,2,N'Дом #1549',N'Дом',24000000,N'Жильцов: 15 · гаражных мест: 30',N'2026-10-09'),
  (40,2,N'Дом #1548',N'Дом',8000000,N'Жильцов: 15 · гаражных мест: 10',N'2026-10-09'),
  (41,2,N'Дом #1547',N'Дом',8000000,N'Жильцов: 11 · гаражных мест: 10',N'2026-10-09'),
  (42,2,N'Дом #1541',N'Дом',300000,N'Жильцов: 4 · гаражных мест: 4',N'2026-10-09'),
  (43,2,N'Дом #1540',N'Дом',120000,N'Жильцов: 2 · гаражных мест: 2',N'2026-10-09'),
  (44,2,N'Дом #1533',N'Дом',100000,N'Жильцов: 2 · гаражных мест: 2',N'2026-10-09'),
  (45,2,N'Дом #1511',N'Дом',1200000,N'Жильцов: 8 · гаражных мест: 8',N'2026-10-09'),
  (46,2,N'Дом #1508',N'Дом',2400000,N'Жильцов: 11 · гаражных мест: 10',N'2026-10-09'),
  (47,2,N'Дом #1507',N'Дом',1900000,N'Жильцов: 11 · гаражных мест: 10',N'2026-10-09'),
  (48,3,N'Superior 90G',N'Premium',17000000,N'Скорость: 290 км/ч · багажник: 100 кг',N'2026-10-09'),
  (49,3,N'Merlin Boat Tayl',N'Premium',20000000,N'Скорость: 300 км/ч · багажник: 70 кг',N'2026-10-09'),
  (50,3,N'Molsheim Brouillurd',N'Premium',29000000,N'Скорость: 340 км/ч · багажник: 30 кг',N'2026-10-09');
INSERT INTO dbo.catalog_items ([id],[category_id],[name],[subtype],[price],[details],[price_updated_at]) VALUES
  (51,3,N'Maranello 296',N'Premium',23000000,N'Скорость: 315 км/ч · багажник: 45 кг',N'2026-10-09'),
  (52,3,N'Horen V5 B10',N'Plus',6900000,N'Скорость: 255 км/ч · багажник: 70 кг',N'2026-10-09'),
  (53,3,N'Daimler WLE',N'Plus',6000000,N'Скорость: 230 км/ч · багажник: 160 кг',N'2026-10-09'),
  (54,3,N'Cornelian Caprece',N'Regular',1200000,N'Скорость: 225 км/ч · багажник: 70 кг',N'2026-10-09'),
  (55,3,N'Cornelian Wolt',N'Electro',1000000,N'Скорость: 215 км/ч · багажник: 90 кг',N'2026-10-09'),
  (56,3,N'Leslie GR',N'Premium',15000000,N'Скорость: 295 км/ч · багажник: 70 кг',N'2026-10-09'),
  (57,3,N'Tatsuro Alphart',N'Plus',5100000,N'Скорость: 225 км/ч · багажник: 100 кг',N'2026-10-09'),
  (58,3,N'Tatsuro Land Cruicer 100',N'Regular',1300000,N'Скорость: 215 км/ч · багажник: 90 кг',N'2026-10-09'),
  (59,3,N'Aikawa 240CX',N'Regular',800000,N'Скорость: 205 км/ч · багажник: 70 кг',N'2026-10-09'),
  (60,3,N'Cornelian S10',N'Regular',300000,N'Скорость: 175 км/ч · багажник: 110 кг',N'2026-10-09'),
  (61,3,N'Tatsuro Corona E170',N'Regular',150000,N'Скорость: 205 км/ч · багажник: 65 кг',N'2026-10-09'),
  (62,3,N'Aikawa GT-R R34',N'Plus',2400000,N'Скорость: 235 км/ч · багажник: 60 кг',N'2026-10-09'),
  (63,3,N'Betsy Chargher LX',N'Regular',2600000,N'Скорость: 225 км/ч · багажник: 80 кг',N'2026-10-09'),
  (64,3,N'Matsuda MX-V ND',N'Regular',2600000,N'Скорость: 230 км/ч · багажник: 50 кг',N'2026-10-09'),
  (65,3,N'Cornelian Corwette C6',N'Regular',3000000,N'Скорость: 240 км/ч · багажник: 90 кг',N'2026-10-09'),
  (66,3,N'Horen RS7',N'Premium',4700000,N'Скорость: 245 км/ч · багажник: 85 кг',N'2026-10-09'),
  (67,3,N'Elon Line S',N'Electro',3700000,N'Скорость: 240 км/ч · багажник: 85 кг',N'2026-10-09'),
  (68,3,N'Elon Line X',N'Electro',3000000,N'Скорость: 230 км/ч · багажник: 85 кг',N'2026-10-09'),
  (69,3,N'Michio GSX-R 1000',N'Plus',2800000,N'Скорость: 280 км/ч · багажник: 0 кг',N'2026-10-09'),
  (70,3,N'Daimler Sprynter Br.907',N'Regular',4000000,N'Скорость: 195 км/ч · багажник: 190 кг',N'2026-10-09'),
  (71,3,N'Wayn F-150 Predator',N'Plus',6800000,N'Скорость: 245 км/ч · багажник: 175 кг',N'2026-10-09'),
  (72,3,N'Wayn Trancit L2H2 W363',N'Diesel',4000000,N'Скорость: 195 км/ч · багажник: 185 кг',N'2026-10-09');
SET IDENTITY_INSERT dbo.catalog_items OFF;

-- properties: 3 строк
SET IDENTITY_INSERT dbo.properties ON;
INSERT INTO dbo.properties ([id],[character_id],[item_id],[purchase_price],[purchased_at]) VALUES
  (1,1,53,6000000,N'2026-12-02'),
  (2,1,43,120000,N'2026-12-02'),
  (3,3,9,500000,N'2026-12-02');
SET IDENTITY_INSERT dbo.properties OFF;

-- transactions: 5 строк
SET IDENTITY_INSERT dbo.transactions ON;
INSERT INTO dbo.transactions ([id],[character_id],[kind],[amount],[note],[created_at]) VALUES
  (1,1,N'income',250000,N'Заработок на работе',N'2026-12-02 11:05:48'),
  (2,1,N'expense',35000,N'Ремонт транспорта',N'2026-12-02 11:05:48'),
  (3,3,N'income',420000,N'Выручка заправки',N'2026-12-02 11:05:48'),
  (4,3,N'expense',90000,N'Налог бизнеса',N'2026-12-02 11:05:48'),
  (5,2,N'income',40000,N'Первые задания',N'2026-12-02 11:05:48');
SET IDENTITY_INSERT dbo.transactions OFF;

-- calculations: 2 строк
SET IDENTITY_INSERT dbo.calculations ON;
INSERT INTO dbo.calculations ([id],[user_id],[item_id],[investment],[income_per_day],[expense_per_day],[payback_days],[created_at]) VALUES
  (1,5,9,500000,60000,15000,12,N'2026-12-02 11:05:48'),
  (2,5,1,1200000,110000,30000,15,N'2026-12-02 11:05:48');
SET IDENTITY_INSERT dbo.calculations OFF;

-- guide_categories: 13 строк
SET IDENTITY_INSERT dbo.guide_categories ON;
INSERT INTO dbo.guide_categories ([id],[emoji],[name],[subtitle],[sort_order]) VALUES
  (1,N'🛠️',N'Подготовка',N'Перед началом игры',1),
  (2,N'🍼',N'Начало игры',N'Полезно для новичков',2),
  (3,N'🎮',N'Основы игры',N'Основной контент на проекте',3),
  (4,N'💼',N'Работы',N'Варианты заработать денег',4),
  (5,N'🏖️',N'Досуг',N'Хорошо провести время',5),
  (6,N'🎉',N'Тематические события',N'Уникальные системные мероприятия',6),
  (7,N'⚔️',N'Противостояния',N'Борьба организаций за влияние',7),
  (8,N'👮🏻‍♂️',N'Гос',N'Все о государственной службе',8),
  (9,N'🏴‍☠️',N'Крайм',N'Все о гос. службе и криминале',9),
  (10,N'👨‍👩‍👦',N'Семьи',N'Играйте все вместе',10),
  (11,N'🏠',N'Недвижимость',N'Все о недвижимости',11),
  (12,N'🚗',N'Транспорт',N'Всё о транспорте и больше',12),
  (13,N'💵',N'Бизнесы',N'Как заработать миллион',13);
SET IDENTITY_INSERT dbo.guide_categories OFF;

-- guides: 109 строк
SET IDENTITY_INSERT dbo.guides ON;
INSERT INTO dbo.guides ([id],[slug],[category_id],[author_id],[title],[summary],[body],[badge],[views],[likes],[reading_minutes],[published_at],[source_url],[status],[sort_order]) VALUES
  (1,N'ustanovka-igry',1,2,N'Установка игры',N'Что нужно купить и установить, чтобы играть на серверах: GTA V Legacy, Rockstar Games Launcher и пролог.',N'Чтобы играть на любом сервере, нужна лицензионная копия Grand Theft Auto V Legacy. Её можно купить в Steam или Epic Games. Если эти способы недоступны в вашем регионе, цифровой ключ Rockstar Games можно купить на сайте Majestic RP: за покупку ключа дополнительно начисляется игровой бонус 1 200 Majestic Коинов. Выберите способ оплаты, укажите почту, на которую придёт ключ, и следуйте инструкции на экране.

## Первый запуск

После покупки и установки запустите игру. Сначала потребуется установить Rockstar Games Launcher — просто нажимайте «Продолжить», пока установка не закончится.

## Пролог

Когда лаунчер установлен, пройдите пролог: он нужен для активации онлайн-режима и доступа к RP-серверам. Пролог заканчивается после первой миссии в зимней локации. Как только на экране появится Майкл, из игры можно выходить: всё необходимое для игры на серверах Majestic RP уже готово.

Дальше переходите к статье «Подключение к серверу».',NULL,495201,9,2,N'2026-09-17',N'https://wiki.majestic-rp.ru/ru/posts/ustanovka-igry',N'published',0),
  (2,N'majestic-id',1,2,N'Majestic ID',N'Единая система аккаунтов: регистрация, привязка старого аккаунта и личный кабинет.',N'Majestic ID — единая система аккаунтов проекта. Это отдельный аккаунт: данные старого игрового аккаунта для него не подходят. Если вы уже играли на сервере, просто создайте новый Majestic ID, а затем привяжите к нему игровых персонажей.

## Регистрация через лаунчер

При первом запуске лаунчера будет предложено войти в Majestic ID. Нажмите «Регистрация», придумайте логин, укажите email, задайте пароль и выберите пол; дату рождения и промокод можно добавить по желанию. На почту придёт шестизначный код подтверждения — после его ввода регистрация завершена. Для входа в игру используйте данные Majestic ID.

## Регистрация через сайт

Кнопка входа находится в правом верхнем углу официального сайта: откроется окно авторизации или регистрации. Шаги те же — логин и email, пароль и пол, затем код из письма. После этого откройте лаунчер и войдите с данными Majestic ID.

## Привязка старого аккаунта

Аккаунты, созданные до появления Majestic ID, нельзя использовать для входа в лаунчер. Зарегистрируйте Majestic ID, зайдите на сервер, где был старый аккаунт, и выберите вариант «У меня уже есть аккаунт». Введите данные серверного профиля (при включённой двухфакторной аутентификации подтвердите вход кодом) и подтвердите привязку. Дальше входите уже по данным Majestic ID.

## Личный кабинет

Личный кабинет открывается в браузере и показывает всех ваших персонажей на всех серверах. Данные разбиты по разделам: основное, инвентарь, статистика, транспорт, имущество, семья, навыки, лицензии и детализация. Кроме того, в кабинете есть топ игроков и организаций со всех серверов и раздел API для разработчиков.',NULL,28508,0,3,N'2026-09-08',N'https://wiki.majestic-rp.ru/ru/posts/majestic-id',N'published',1),
  (3,N'servery-gta-5-rp',1,2,N'Серверы GTA 5 РП',N'19 игровых серверов с одинаковым функционалом: даты открытия и как выбрать сервер.',N'На проекте работают 19 серверов Majestic РП, и функционал на всех одинаковый. Выбирать сервер лучше по среднему онлайну: где вам комфортнее играть.

## Список серверов и даты открытия

- 1. New York — 28.12.2019
- 2. Detroit — 15.05.2020
- 3. Chicago — 27.05.2020
- 4. San Francisco — 03.07.2020
- 5. Atlanta — 05.11.2021
- 6. San Diego — 14.11.2021
- 7. Los Angeles — 28.12.2022
- 8. Miami — 17.06.2023
- 9. Las Vegas — 09.12.2023
- 10. Washington — 08.03.2024
- 11. Dallas — 11.06.2024
- 12. Boston — 16.08.2024
- 13. Houston — 13.12.2024
- 14. Seattle — 31.01.2025
- 15. Phoenix — 12.06.2025
- 16. Denver — 24.10.2025
- 17. Portland — 19.12.2025
- 18. Orlando — 14.03.2026
- 19. Memphis — 11.06.2026

Текущий онлайн серверов смотрите на главной странице. Как подключиться к серверу, описано в статье «Подключение к серверу».',NULL,788464,14,1,N'2026-07-26',N'https://wiki.majestic-rp.ru/ru/posts/servery-gta-5-rp',N'published',2),
  (4,N'podklyuchenie-k-serveru',1,2,N'Подключение к серверу',N'Что нужно, чтобы зайти на сервер: лаунчер, Majestic ID, системные требования.',N'Чтобы начать играть, нужно скачать лаунчер Majestic и создать аккаунт Majestic ID. Лаунчер запускает игру, следит за её стабильностью и позволяет управлять графическими модами на вкладке «Моды».

## Системные требования

Минимальная конфигурация компьютера:

- система: Windows 10, 64 бит;
- процессор: Intel Core i5 3470 (3,2 ГГц) или AMD FX-8350 (4 ГГц);
- оперативная память: 8 ГБ;
- видеокарта: NVIDIA GTX 660 или AMD HD 7870, по 2 ГБ памяти;
- место на диске: 500 МБ под лаунчер и 30 ГБ под файлы сервера;
- звуковая карта, совместимая с DirectX 10.

## Вход в игру

Запустите лаунчер и нажмите «Играть» на нужном сервере. Лаунчер сам скачает и установит файлы, после чего игра запустится автоматически. Если появился экран загрузки с дисклеймером, подключение прошло успешно.',NULL,287186,6,2,N'2026-07-15',N'https://wiki.majestic-rp.ru/ru/posts/podklyuchenie-k-serveru',N'published',3),
  (5,N'zashita-accaunta',1,2,N'Защита аккаунта',N'Как защитить аккаунт от взлома: почта, пароль, двухфакторная аутентификация и привязки в игре.',N'Попытки взлома на серверах случаются часто и могут привести к потере данных, предметов и личной информации. Надёжный пароль и двухфакторная аутентификация — основа безопасности аккаунта.

> Используйте сложные пароли и обязательно включите двухфакторную аутентификацию: даже при утечке пароля войти в аккаунт без кода из приложения не получится.

## Защита в лаунчере

После входа в лаунчер нажмите на иконку профиля в левом нижнем углу. Там доступны три уровня защиты: электронная почта, пароль и двухфакторная аутентификация. Для смены почты или пароля нужно ввести текущий пароль.

## Двухфакторная аутентификация

Нажмите «Активировать» в разделе Google Authenticator, установите приложение на телефон, добавьте новый аккаунт через QR-код или сгенерированный ключ и подтвердите подключение шестизначным кодом.

## Дополнительная защита в игре

Дополнительные настройки находятся в меню F2 → «Настройки» → «Безопасность».

- Номер телефона: привязка упрощает восстановление доступа; на номер приходит код подтверждения.
- Twitch: привязка нужна для получения дропов и наград; ссылку из окна нужно открыть в браузере, где вы уже вошли в Twitch.
- Telegram: бот присылает уведомления; для привязки отсканируйте QR-код с экрана и подтвердите создание привязки.

## Уведомления Telegram

Бот может сообщать о подозрительной активности и наказаниях, о налогах на дом, квартиру, офис, склад и бизнес за 1–7 дней до конфискации, о событиях контроля территорий, победе на аукционе, продаже предмета, перебитой ставке и поступлении предмета на склад.',NULL,161931,16,4,N'2026-08-08',N'https://wiki.majestic-rp.ru/ru/posts/zashita-accaunta',N'published',4),
  (6,N'problemy-i-resheniya',1,2,N'Проблемы и решения',N'Самые частые технические ошибки при запуске игры и способы их устранения.',N'В статье собраны самые распространённые технические проблемы игроков и порядок действий для каждой из них. После любых исправлений перезагрузите компьютер и попробуйте войти в игру снова.

## Чёрный экран при заходе в игру

Запустите лаунчер от имени администратора, проверьте целостность файлов игры, обновите драйверы, попробуйте сменить IP-адрес и по возможности используйте SSD-накопитель.

## Ошибка внедрения патча или закрытие игры при запуске

- отключите антивирус и удалите программы и оверлеи, которые вмешиваются в игру: Razer Cortex и Synapse, Xbox Game Bar, OneDrive, MSI Afterburner, Rivatuner, BetterDiscord, античиты других игр и т. п.;
- проверьте файлы GTA 5, а если не помогло — переустановите игру начисто;
- в настройках лаунчера (раздел «Дополнительно») почините права доступа, принудительно проверьте файлы и очистите временные файлы;
- поставьте стабильную версию видеодрайвера, не обязательно самую новую.

## Проблемы с соединением

При ошибках «Server not responding» и «Не удалось подключиться к HTTP серверу» отключите антивирус (особенно Kaspersky, Avast, AVG), удалите программы из списка выше, отключите прокси и средства обхода блокировок и попробуйте сменить IP-адрес.

## Не работает голосовая система

Смените IP-адрес и отключите антивирус. Затем проверьте настройки: громкость голосового чата в меню F1 и F2 должна быть больше нуля, а блокировка голосового чата игроков — выключена.

## Проблемы с отображением одежды

Выполните те же действия по починке файлов в лаунчере и убедитесь, что установлена чистая версия GTA V Legacy без графических модов (Redux, Natural Vision и подобных).

## Требуется активация игры

Смените IP-адрес, переустановите Rockstar Launcher, отключите антивирус и брандмауэр Windows и убедитесь, что в игре нет модификаций.

## Файлы скачиваются медленно

Смените IP-адрес, выберите серверы файлов Berlin или Warsaw, ставьте лаунчер и игру на SSD и запускайте лаунчер от имени администратора.

## Social Club уже использован на другом аккаунте

Ошибка часто появляется при неверных данных входа; при необходимости воспользуйтесь формой восстановления. Выключите роутер на 15 секунд, смените IP-адрес и удалите папку Rockstar Games в «Моих документах». Если не помогло, придётся завести новый Social Club, который раньше не использовался на проекте.

## Если проблема осталась

Обратитесь в техническую поддержку проекта в официальном Discord.',NULL,594031,6,3,N'2026-09-28',N'https://wiki.majestic-rp.ru/ru/posts/problemy-i-resheniya',N'published',5),
  (7,N'dopolnitelnoe-po',1,2,N'Дополнительное ПО',N'Программы, которые снижают число вылетов и помогают записывать видеодоказательства.',N'Для стабильной работы игры рекомендуется поставить дополнительное программное обеспечение. Его делят на две группы: программы, которые уменьшают количество ошибок, и программы для записи экрана.

## ПО для исключения ошибок

Чтобы игра реже вылетала, установите свежие версии Visual C++ Redistributable и DirectX, а также обновите драйвер видеокарты (NVIDIA или AMD) до актуальной версии.

## ПО для записи экрана

В спорных ситуациях с игроками или администрацией обычно нужны видеодоказательства. Записывать видео можно через Nvidia App (только видеокарты NVIDIA), Radeon ReLive (только AMD) или бесплатную программу OBS.',NULL,414727,9,1,N'2026-07-26',N'https://wiki.majestic-rp.ru/ru/posts/dopolnitelnoe-po',N'published',6),
  (8,N'licenzii',2,2,N'Лицензии',N'Какие лицензии нужны для транспорта, оружия, работ и адвокатской практики, сколько они стоят и как их получить.',N'Чтобы водить транспорт, заниматься некоторыми профессиями и носить оружие, нужны лицензии — это часть игровой механики.

## Водительские права

Категории Drive: D и Drive: M нужны для легковых автомобилей и мотоциклов; их выдают после теоретического и практического экзаменов в автошколе. CDL — лицензия на коммерческий транспорт: категория B — пикапы и грузовики, категория A — седельные тягачи. При прохождении начального квеста на права Drive D лицензия CDL: B выдаётся автоматически.

## Лицензия на оружие

CDWL даёт право покупать и носить оружие и снаряжение в оружейных магазинах. Её выдают сотрудники LSPD или LSCSD: нужно прийти в департамент и дождаться свободного лицензора; пригодятся знание закона об оружии и медицинская справка. Стоимость зависит от сервера — от 10 000 $ до 27 500 $, а на некоторых серверах экзамен платный (от 3 000 $ до 10 000 $).

## Условия доступа к оружию

- игрок 1 уровня не может пользоваться оружием и получить лицензию (исключение — покупка стартового набора Platinum, с ним лицензия выдаётся);
- игрок 2 уровня оружием пользоваться не может, но может получить лицензию у сотрудников LSPD или LSCSD;
- с 3 уровня оружием можно пользоваться независимо от лицензии.

## Рабочие лицензии

Лицензия на рыбалку (3 000 $) нужна для законной ловли и покупки некоторых снастей, лицензия на охоту (10 000 $) — чтобы брать охотничьи заказы. Оформляются у NPC в здании правительства; нужного NPC видно на карте внутри здания.

## Адвокатская лицензия

Позволяет оказывать юридическую помощь и получать вызовы от задержанных игроков. Оформляется в здании правительства. Цена зависит от сервера: от 100 000 $ до 250 000 $, на некоторых серверах нужно сдать платный экзамен (15 000–30 000 $). Лицензия выдаётся на 30 дней и без продления не действует.

## Изъятие лицензий

Лицензию могут забрать за нарушение связанных с ней правил: за нарушение оружейного закона — CDWL, за проблемы с природными ресурсами — лицензию на рыбалку или охоту.

## Медицинские справки

Справка о физическом здоровье стоит 2 500 $, о психическом — 5 000 $. Их выдаёт сотрудник EMS в любой больнице после медицинских тестов. Полный комплект справок нужен для вступления в любую государственную фракцию, кроме EMS и Weazel News.',N'Обновлено',14616,1,2,N'2026-09-17',N'https://wiki.majestic-rp.ru/ru/posts/licenzii',N'published',0),
  (9,N'telefon',2,2,N'Телефон',N'Приложения телефона персонажа: связь, банк, транспорт, группа, адвокаты, радио и другое.',N'Телефон помогает держать связь и следить за делами персонажа. Чтобы пользоваться всеми функциями, нужна сим-карта из магазина 24/7. Достать телефон можно клавишей «Стрелка вверх», убрать — той же клавишей; на заблокированном экране видны непрочитанные сообщения, пропущенные звонки и погода.

## Звонки, сообщения и контакты

Приложения «Телефон», «Сообщения» и «Контакты» есть всегда. В сообщениях можно отправить геолокацию (на карте появится метка места) или фото из галереи.

## Auto Plus

Показывает список автомобилей по вкладкам: весь транспорт, личный, арендованный, по ключу, семейный и коммерческий. Кнопка «Доставить на парковку» подгоняет машину; если вы далеко, на карте прокладывается маршрут к ней.

## Банк

Позволяет переводить деньги по номеру счёта или телефона, оплачивать штрафы за нарушение ПДД и имущество, пополнять баланс телефона и смотреть состояние счёта или вклада.

## Погода

Показывает погоду и прогноз, а также бонусы работ, зависящие от времени суток и погоды: например, в солнечную погоду у фермера быстрее растёт урожай.

## Группа

Для совместной игры: планирование задач, текстовый и голосовой чат, отображение участников на миникарте и предупреждения об опасности.

## Адвокаты

Здесь находится список частных адвокатов. Вызвать адвоката можно только с территории КПЗ.

## Uber Drive

После трудоустройства в такси принимайте вызовы в этом приложении; при включённых уведомлениях держать телефон открытым не нужно.

## Настройки и радио

В настройках меняются обои, рингтон, звук уведомлений, яркость и режим «Не беспокоить». Радио продолжает играть, даже если убрать телефон.

## Weazel News, камера и календарь

Через «Weazel News» можно смотреть и подавать объявления, камера делает снимки (они сохраняются в «Фото»), а календарь подскажет дату и день недели.

## Оператор

Связь и интернет оплачиваются по тарифу. В приложении «Оператор» виден тариф и сумма ежедневного списания, там же пополняется счёт телефона.',NULL,81252,1,4,N'2026-09-08',N'https://wiki.majestic-rp.ru/ru/posts/telefon',N'published',1),
  (10,N'vzaimodejstvie',2,2,N'Меню взаимодействий',N'Клавиша G, чат-команды, основные клавиши управления, ООС-режим и мини-игра «Камень, ножницы, бумага».',N'Большинство действий с игроками и транспортом выполняется через меню взаимодействий (клавиша G при наведении на объект). Часть функций доступна текстовыми командами.

## Меню взаимодействий

Набор действий зависит от того, с кем и в какой роли вы взаимодействуете. С обычным игроком можно показывать документы, передавать наличные, пожимать руку, создавать группу и приглашать в неё, использовать эмоции, торговать, брать человека на руки и играть в «камень, ножницы, бумага». Если вы состоите во фракции или семье, добавляются вкладки с фракционными, незаконными или семейными действиями.

## Транспорт

У личного транспорта клавиша G позволяет открывать и закрывать двери, капот и багажник, снимать и устанавливать номера, чинить замок, толкать машину, делать дубликат ключа, менять замок и садиться в машину.

## Команды

- /promo — ввести промокод после регистрации;
- /report — пожаловаться на игрока администрации (укажите динамический ID нарушителя и подробно опишите ситуацию);
- /vmute — заглушить игрока для себя (повторный ввод возвращает звук);
- /w — шёпот выбранному игроку, /s — крик в расширенном радиусе;
- /b — сообщение в ООС-чат;
- /me и /do — описание действий и ситуации от третьего лица;
- /f и /fb — фракционный IC- и ООС-чат, /c и /cb — семейный, /g и /gb — групповой.

## Клавиши

- F2 — основная панель: персонаж, анимации, справка, жалобы, настройки, донат и сезонный пропуск;
- F3 — навигатор; F6 — включить или выключить подсказки;
- N — голосовой чат, M — рация;
- I — инвентарь; J — ремень безопасности; B — двигатель (вне машины — указать пальцем); L — открыть или закрыть транспорт;
- Ё (тильда) — курсор для интерфейса; E — поднять предмет, сесть на скамейку, взаимодействие, в машине — гудок;
- X — круговое меню анимаций (до 8 анимаций); Backspace — остановить анимацию;
- «Стрелка вверх» — телефон, «Стрелка вниз» — планшет.

## ООС-режим

ООС-режим показывает, что игрок вышел на время или восстанавливается после ранения; «Луна» над головой означает AFK. Клавишу для режима нужно назначить в «Бинд-клавиш».

## Камень, ножницы, бумага

Мини-игра доступна с 1 уровня, есть режимы «Дуэль» и «Групповая игра». Можно играть просто так или на счастливый пенни — предмет, который забирают у рулетки в казино раз в 24 часа (с 3 уровня).',NULL,306238,10,6,N'2026-09-18',N'https://wiki.majestic-rp.ru/ru/posts/vzaimodejstvie',N'published',2),
  (11,N'avtoshkola',2,2,N'Автошкола',N'Где и как получить водительские права: категории, цены и практический экзамен.',N'В автошколе выдают водительские лицензии: без них за рулём можно получить штрафы. Здание находится рядом с аэропортом Лос-Сантоса; найти его можно в навигаторе (F3 → «Важное» → «Автошкола»).

## Запись на экзамен

В холле вас встретит NPC. Пройдите по коридору и зайдите в первую дверь слева: в классе стоит бот-экзаменатор. Подойдите к нему, нажмите E и выберите категорию прав.

## Виды лицензий

- Drive D — легковые автомобили для повседневной езды, подходит новичкам; 2 500 $;
- Drive M — мотоциклы; 1 000 $;
- CDL B — коммерческий транспорт: пикапы, микроавтобусы, грузовики; 5 000 $;
- CDL A — тяжёлые грузовики и тягачи с прицепом; 15 000 $.

## Практическое задание

Нужно проехать по маршруту, следуя маркерам на карте и не сталкиваясь с людьми, автомобилями и объектами. Если экзамен провален, деньги не возвращаются, но пересдать можно сразу. После успешного маршрута права выдаются автоматически.

> При прохождении начального квеста на получение Drive D вы автоматически получаете лицензию CDL B.',NULL,350372,3,2,N'2026-07-19',N'https://wiki.majestic-rp.ru/ru/posts/avtoshkola',N'published',3),
  (12,N'kvesty',2,2,N'Начальные задания',N'Цепочка личных заданий для новичка: что нужно сделать в каждом и какие награды получить.',N'При первом входе на сервер доступны личные задания: они знакомят с механиками игры. Задания выдают персонажи-наставники (Путеводитель, Билл, Рагнар, Джо).

## «Страна победившей бюрократии»

Арендуйте транспорт у Путеводителя, заведите двигатель, откройте банковский счёт, загляните в банкомат и поговорите с Путеводителем.

## «Обед по расписанию»

Съешьте бургер и выпейте колу: предмет из инвентаря используется правой кнопкой мыши. Еда и напитки восполняют голод и жажду и продаются в супермаркете.

## «Тяжелый труд воспитывает характер»

Узнайте о работе шахтёра и заработайте на шахте 600 $. О других работах расскажет навигатор (F3), а прокачка навыков делает работу прибыльнее.

## «Освоение новых технологий»

Купите SIM-карту в супермаркете, вызовите такси через «Контакты» и поговорите с Путеводителем. Наградой будет «Обычный кейс»: открывается в F2 → «Магазин» → «Кейсы».

## «Бойтесь, пешеходы, я получил права»

Получите права Drive D в автошколе. Если права уже есть, просто начните экзамен у бота-экзаменатора: задание засчитается без оплаты. Вместе с Drive D выдаётся лицензия CDL B.

## «Ночная жизнь», «Хороший мальчик», «Водолаз»

Поговорите с барменом, выпейте коньяк, включите анимацию на танцполе и наденьте штаны; найдите собаку в отмеченной зоне; найдите сумку у моста и отдайте пакет Биллу.

## «Это называется стиль»

Посетите барбершоп, магазин одежды и тату-салон (награда — обычный кейс), затем поговорите с Биллом: наградой будет автомобиль Declasse Tornado.

## «Семья превыше всего», «Пятилетку в неделю»

Заберите машину из автосервиса и передайте посылку бабушке Билла. Затем узнайте про мировые задания, заполните шкалу мирового задания на 10 % и сообщите Биллу; за еженедельные задания дают Majestic Коины.

## Работы и рынок

В заданиях «Натуральный продукт» и «Новый пират» нужно собрать апельсины на ферме и найти сокровища металлоискателем, а добытое продать на рынке: цены меняются, поэтому иногда стоит подождать. В «Шнырь-курьере» и «Перевозчике» нужно купить сигареты и перевезти 5 грузов на транспорте дальнобойщика.

## Рыбалка, почта и казино

Купите наживку и удочку, поймайте рыбу (при вываживании жмите A и D против движения рыбы), устройтесь почтальоном и начните совместную работу через «Группу» — вдвоём доход выше. В казино купите фишки и сделайте ставки в рулетку и Blackjack.

## Финал

Купите транспорт в автосалоне или на маркетплейсе (нужно свободное гаражное место), установите тюнинг в Los Santos Customs и вступите в любую фракцию.',NULL,675617,10,7,N'2026-07-17',N'https://wiki.majestic-rp.ru/ru/posts/kvesty',N'published',4),
  (13,N'pervie-shagi',2,2,N'Первые шаги',N'Где вы появитесь после создания персонажа и что сделать в первую очередь.',N'После регистрации и настройки персонажа вы появитесь в одной из шести точек: аэропорт, Чумаши, автовокзал, Палето-Бэй, Сэнди-Шорс или рядом с каналами Веспуччи. Рядом всегда стоит бот-помощник: нажмите E, чтобы получить начальные задания или арендовать транспорт.

> Рекомендуем сразу выполнять начальные задания: они дают телефон и другие стартовые предметы и знакомят с базовыми механиками сервера.

## Банковская карта

Чтобы получать ежечасные выплаты по безработице или зарплату в организации, нужно получить банковскую карту. Подробности — в статье «Банковская система».',NULL,397379,13,2,N'2026-08-18',N'https://wiki.majestic-rp.ru/ru/posts/pervie-shagi',N'published',5),
  (14,N'demorgan',3,2,N'Федеральная Тюрьма',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/demorgan',N'published',0),
  (15,N'ezhednevnye-nagrady',3,2,N'Ежедневная активность',N'Серии активности и награды в Majestic Коинах за время в игре.',N'Ежедневная активность — система, в которой можно зарабатывать Majestic Коины за время, проведённое в игре. Со временем к наградам добавляется подарок с ценными призами.

## Серии

Каждый день есть две основные цели: сначала отыграть 3 часа, затем ещё 2 часа. Их выполнение увеличивает серию активности. Третья и четвёртая цели дополнительные и на серию не влияют, но чем она длиннее, тем выше награды за них:

- после 10 дней награда за третью цель растёт на 25 MC, а за четвёртую выдаётся ежедневный подарок;
- после 20 дней награда за третью цель растёт ещё на 25 MC.

Если в какой-то день не выполнены обе основные цели, серия теряет 2 дня прогресса, а после 10 пропущенных подряд дней сбрасывается полностью.

## Награды

- дни 1–10: 3 часа — 100 MC, 2 часа — 100 MC, 1 час — 25 MC, ещё 1 час — 25 MC;
- дни 11–20: 100 MC, 100 MC, 50 MC и подарок;
- после 20 дней: 100 MC, 100 MC, 75 MC и подарок.

Во время сезонного пропуска к наградам за основные цели добавляются очки пропуска.

## Подарок

Ежедневный подарок может содержать автомобили, Majestic Коины и другие ценные награды.',NULL,5629,0,2,N'2026-08-18',N'https://wiki.majestic-rp.ru/ru/posts/ezhednevnye-nagrady',N'published',1),
  (16,N'koleso-udachi',3,2,N'Колесо удачи',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/koleso-udachi',N'published',2),
  (17,N'podpiska-majestic-premium',3,2,N'Подписка Majestic Премиум',N'Что даёт подписка: бонусы сразу и по мере накопления дней, заморозка и бесплатный автомобиль.',N'Majestic Premium — подписка с набором преимуществ для всех персонажей одного аккаунта. Часть бонусов открывается сразу, часть — по мере накопления дней подписки.

> Купить подписку можно на 7, 30, 90 или 180 дней: F2 → «Магазин» → «Majestic Premium». Её также выдают за начальные задания, в некоторых кейсах и в наградах сезонного пропуска.

## Заморозка

Когда срок подписки заканчивается, она замораживается: бонусы отключаются, а накопленные активные дни ежедневно уменьшаются на 1. Заморозка длится до 30 дней; если за это время не продлить подписку, прогресс сбрасывается.

## Бонусы сразу

- выделение объявлений на маркетплейсе и скидка 50 % на его услуги;
- ожидание в больнице 60 секунд вместо 180, появление с 90 HP вместо 10;
- доход на работах и личных контрактах на 25 % выше, двойной игровой опыт со 2 уровня;
- прибавка к зарплате 2 000 $/час и пособие по безработице 1 200 $/час;
- налоги можно оплатить на 4 недели вперёд, лимит передачи наличных 20 000 $, лимит снятия в банкомате 500 000 $;
- хранение на складе маркетплейса 96 часов вместо 48.

## Бонусы со временем

- 5 дней: можно самостоятельно покинуть несиловую фракцию, ускорение прокачки навыков на 10 % (20 % и 30 % позже);
- 20–35 дней: скидка 3 % на продажу фишек в казино, появление в больнице со 100 HP, жетон колеса удачи каждые 4 часа;
- 25–60 дней: вдвое реже автомобильные штрафы, дополнительные гаражные места, досрочное закрытие вклада, сокращение срока в тюрьме;
- 70–110 дней: медленнее расход сытости и жажды, скидка 50 % на перелёт, +5 % к доходу;
- 120–180 дней: скидка 15 % на обвесы в Los Santos Customs, защита от болезней, карта VIP без платы, выбор места появления после смерти.

## Бесплатный автомобиль

Начиная с 10 дня подписки раз в 30 дней можно получать автомобиль. Он не занимает гаражное место, его нельзя продать, передать, сдать в аренду или на свалку. Новый автомобиль заменяет прежний.',NULL,21363,2,5,N'2026-09-24',N'https://wiki.majestic-rp.ru/ru/posts/podpiska-majestic-premium',N'published',3),
  (18,N'gruppa',3,2,N'Группа',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/gruppa',N'published',4),
  (19,N'marketplejs',3,2,N'Маркетплейс',N'Внутриигровая торговая площадка: разделы, аукционы, склад хранения и ограничения.',N'Маркетплейс — единое место, где можно покупать, продавать и обмениваться вещами, транспортом, недвижимостью, бизнесами и многим другим. Для редких предложений работают аукционы, а транспорт можно взять в аренду.

## Расположение

Главное здание отмечено в навигаторе: F3 → «Важное» → «Маркетплейс». Кроме него по карте есть ещё 6 пунктов выдачи, где можно сдать вещи на склад и забрать покупки.

## Аукцион

Редкие и востребованные товары продаются через ставки: побеждает тот, кто предложил больше к окончанию таймера. Регулярно выставляются изъятые квартиры, дома, банкоматы и бизнесы. Если вашу ставку перебили, деньги возвращаются на счёт. Когда до конца остаётся меньше получаса, каждое повышение ставки сбрасывает таймер до 30 минут.

## Разделы маркетплейса

- Транспорт — в объявлении видны тюнинг, техническое состояние и номера;
- Недвижимость — местоположение, количество гаражных мест и максимум жильцов;
- Бизнес и банкоматы — точное расположение и доход за сутки, месяц и год;
- Предметы, одежда и аксессуары; услуги и прочее — приглашения в семьи, предложения работы, аренда;
- Аренда транспорта — на несколько часов или дней; штрафы платит арендатор, при отмене аренды деньги не возвращаются;
- Номерные знаки и тюнинг — номера, винилы, обвесы, рамки, диски.

## Склад хранения

Склад принимает предметы, выставленные на продажу или купленные на маркетплейсе; ограничений по вместимости нет. За размещение объявления платите вы: цена зависит от категории и стоимости товара.

- купленные вещи хранятся на складе 48 часов, с подпиской Majestic Премиум — 96 часов;
- непроданный товар возвращается на склад, где его нужно забрать в течение 48 часов, иначе он изымается без компенсации;
- предметы со склада нужно выставить на продажу в течение 3 часов; срок объявления — от 5 до 120 часов.

## Ограничения

- транспорт, бизнес, банкоматы и недвижимость не нужно сдавать на склад, но после покупки их необходимо забрать;
- оружие с модификациями выставить нельзя — сначала снимите обвесы;
- госслужащим запрещено продавать госимущество и нелегальные вещества;
- транспорт без номерных знаков нельзя продать или сдать в аренду.',NULL,53318,6,6,N'2026-09-24',N'https://wiki.majestic-rp.ru/ru/posts/marketplejs',N'published',5),
  (20,N'rynok',3,2,N'Рынок',N'Торговцы рынка: что у них можно купить и что продать.',N'На рынках продают и покупают разные товары. Основные площадки находятся в Лос-Сантосе, Палето-Бэй и округе Сэнди-Шорс. Цены регулярно меняются, поэтому иногда выгоднее подождать с продажей.

## Торговцы

- Оружейник — продаёт бинокль и биту и скупает только сломанное оружие;
- Пиротехник — продаёт четыре вида коробок с фейерверками;
- Грибник — скупает грибы, собранные на работе грибника;
- Эколог — скупает находки из земли и по штату: руду, пластик, провода, металлолом и другое;
- Портной — принимает носимые вещи;
- Механик — продаёт лопату, отмычку, зонт, палатку, микрофон, видеокамеру, металлоискатель, фонарик и бритву;
- Ювелир — скупает ценности: золотой слиток, статуэтки, древнюю тарелку, коллекцию часов;
- Кассир ларька — продаёт еду и напитки: кофе, пиво, гамбургер, пончики, вишнёвый пирог;
- Рыбак, дровосек, фермер и мясник — покупают рыбу, древесину, продукты с фермы и мясо со шкурами; дровосек также продаёт топор.',NULL,174095,5,3,N'2026-07-20',N'https://wiki.majestic-rp.ru/ru/posts/rynok',N'published',6),
  (21,N'bank-2',3,2,N'Банковская система',N'Банковские карты и тарифы, вклады, банкоматы и режим работы отделений.',N'Банк позволяет хранить деньги на счёте, переводить и снимать средства, пользоваться картами и открывать вклады. При ограблении можно потерять только наличные: деньги на счёте остаются в безопасности.

> Отделения банка работают с 9:00 до 22:00. Ежедневно с 13:00 до 14:00 — перерыв, операции в отделении недоступны.

## Банкоматы

Банкоматы позволяют снимать наличные со счёта, вносить их и пополнять баланс телефона без визита в отделение. Комиссию устанавливает владелец конкретного банкомата, поэтому проверяйте условия перед подтверждением операции.

## Банковские карты

Тариф карты определяет стоимость обслуживания, лимит операций без комиссии и кэшбэк. Если на счёте не хватает денег на обслуживание, внести платёж можно наличными в отделении.

## Тариф Standart

- обслуживание — 1 500 $ в месяц;
- лимит без комиссии — 500 000 $ в месяц;
- сверх лимита — комиссия 6 %, не более 25 000 $ за операцию;
- кэшбэка нет.

## Тариф Premium

- обслуживание — 25 000 $ в месяц;
- лимит без комиссии — 2 000 000 $ в месяц;
- сверх лимита — комиссия 5 %, не более 35 000 $ за операцию;
- кэшбэк 1 % (не более 2 500 $ за операцию и 50 000 $ в месяц).

## Тариф VIP

- обслуживание — 75 000 $ в месяц;
- лимит без комиссии — 15 000 000 $ в месяц;
- сверх лимита — комиссия 4 %, не более 50 000 $ за операцию;
- кэшбэк 3 % (не более 10 000 $ за операцию и 150 000 $ в месяц).

> Покупки через маркетплейс в программе кэшбэка не участвуют.

## Вклады

Проценты начисляются автоматически каждый час во время PayDay. При открытии нужно указать сумму и срок в часах, итоговый доход рассчитывается заранее.

- «Сохраняй»: 0,1 % в час, сумма от 50 000 $ до 5 000 000 $, пополнение и досрочное закрытие доступны в любой момент;
- «Развивай»: 0,12 % в час, от 500 000 $ до 7 000 000 $, пополнять можно, досрочно снять нельзя;
- «Управляй»: 0,15 % от первоначальной суммы в час, от 1 000 000 $ до 10 000 000 $, пополнение и досрочное закрытие недоступны.',NULL,21016,5,5,N'2026-08-24',N'https://wiki.majestic-rp.ru/ru/posts/bank-2',N'published',7),
  (22,N'universitet',3,2,N'Университет',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/universitet',N'published',8),
  (23,N'makrosy',3,2,N'Макросы',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/makrosy',N'published',9),
  (24,N'professii',4,2,N'Всё о работах',N'Все легальные и нелегальные работы, уровни доступа и бонусы за совместную работу.',N'Работы позволяют зарабатывать деньги и развивать навыки. Одни профессии рассчитаны на спокойную добычу ресурсов, другие — на перевозки, командные задания или рискованные криминальные активности. Большинство работ открывается при достижении нужного уровня персонажа; альтернативный путь — получить 2 ранг на одной из профессий предыдущего этапа.

## Легальные работы

- Шахтёр — стартовая работа: добыча и сдача руды.
- Строитель и собиратель (с 1 уровня) — этапы строительства; поиск растений и ресурсов по штату.
- Повар и рыбак (со 2 уровня) — мини-игры и продажа блюд; снасти, приманки и секретные зоны.
- Таксист и кладоискатель (со 2 уровня или 2 ранг шахтёра или строителя) — перевозка пассажиров; металлоискатель на пляжах.
- Мусорщик и фермер (с 3 уровня или 2 ранг рыбака или кладоискателя) — сбор мешков по маршруту; урожай и продажа скупщику.
- Грибник (с 4 уровня) — грибы в особых зонах, погодные бонусы.
- Охотник, карьерщик и водитель автобуса (с 5 уровня) — охотничьи заказы, руда в карьере, маршруты с повышенной оплатой в часы пик.
- Лесоруб (с 6 уровня), почтальон (с 7), электрик (с 8) — рубка деревьев, доставка посылок, выезды к неисправностям.
- Инкассатор и пожарный (с 9 уровня) — пополнение банкоматов; тушение пожаров, в том числе командой.
- Дальнобойщик (с 10 уровня) — грузовые заказы и конвойные доставки.

## Нелегальные работы

- Закладчик (с 4 уровня) — доставка запрещённых товаров по точкам.
- Сыщик (с 6 уровня) — поиск схронов и контрабандных ящиков, бои с охраной.
- Грабитель домов (с 7 уровня) — наводки, сигнализация, сейфы.
- Угонщик (с 8 уровня) — поиск заказанных машин и доставка в точку сдачи.

## Бонусы и совместная работа

Для шахтёра, строителя, мусорщика, почтальона и инкассатора групповой бонус — 4 % вдвоём, 9 % втроём и 15 % вчетвером; для электрика — 10 %, 14 % и 20 %. Пожарные могут выполнять общий вызов группой до четырёх человек (прибавка до 30 %), а дальнобойщики после открытия умения «Конвой» перевозят груз конвоем.

> Перед началом работы откройте профильный гайд и проверьте уровень доступа, стоимость аренды транспорта или инструментов, временные бонусы и способ получения оплаты.',NULL,18780,0,5,N'2026-08-24',N'https://wiki.majestic-rp.ru/ru/posts/professii',N'published',0),
  (25,N'shahter',4,2,N'Шахтёр',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/shahter',N'published',1),
  (26,N'stroitel',4,2,N'Строитель',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/stroitel',N'published',2),
  (27,N'sobiratel',4,2,N'Собиратель',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/sobiratel',N'published',3),
  (28,N'kulinariya',4,2,N'Повар',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/kulinariya',N'published',4),
  (29,N'rybak',4,2,N'Рыбак',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/rybak',N'published',5),
  (30,N'taksist',4,2,N'Таксист',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/taksist',N'published',6),
  (31,N'klady-2',4,2,N'Кладоискатель',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/klady-2',N'published',7),
  (32,N'musorshik',4,2,N'Мусорщик',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/musorshik',N'published',8),
  (33,N'fermer',4,2,N'Фермер',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/fermer',N'published',9),
  (34,N'ohota',4,2,N'Охотник',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ohota',N'published',10),
  (35,N'gribnik',4,2,N'Грибник',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/gribnik',N'published',11),
  (36,N'zakladchik',4,2,N'Закладчик',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/zakladchik',N'published',12),
  (37,N'karershik',4,2,N'Карьерщик',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/karershik',N'published',13),
  (38,N'voditel-avtobusa',4,2,N'Водитель автобуса',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/voditel-avtobusa',N'published',14),
  (39,N'lesorub',4,2,N'Лесоруб',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/lesorub',N'published',15),
  (40,N'tajniki',4,2,N'Сыщик',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/tajniki',N'published',16),
  (41,N'pochtalon',4,2,N'Почтальон',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/pochtalon',N'published',17),
  (42,N'ograblenie-domov',4,2,N'Ограбление домов',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ograblenie-domov',N'published',18),
  (43,N'elektrik',4,2,N'Электрик',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/elektrik',N'published',19),
  (44,N'ugon-avto',4,2,N'Угон авто',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ugon-avto',N'published',20),
  (45,N'inkassator',4,2,N'Инкассатор',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/inkassator',N'published',21),
  (46,N'pozharnyj',4,2,N'Пожарный',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/pozharnyj',N'published',22),
  (47,N'dalnobojshik',4,2,N'Дальнобойщик',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/dalnobojshik',N'published',23),
  (48,N'kazino',5,2,N'Игорная зона',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/kazino',N'published',0),
  (49,N'maze-bank-arena',5,2,N'Majestic Арена',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/maze-bank-arena',N'published',1),
  (50,N'drift',5,2,N'Дрифт',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/drift',N'published',2);
INSERT INTO dbo.guides ([id],[slug],[category_id],[author_id],[title],[summary],[body],[badge],[views],[likes],[reading_minutes],[published_at],[source_url],[status],[sort_order]) VALUES
  (51,N'armresling',5,2,N'Армреслинг',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/armresling',N'published',3),
  (52,N'inside-bets',5,2,N'Inside Bets',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/inside-bets',N'published',4),
  (53,N'mirovye-kvesty',5,2,N'Мировые задания',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/mirovye-kvesty',N'published',5),
  (54,N'vne-kampusa-nevermora-2026',6,2,N'Вне кампуса Невермора 2026',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/vne-kampusa-nevermora-2026',N'published',0),
  (55,N'letnee-priklyuchenie-2026',6,2,N'Летнее приключение 2026',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/letnee-priklyuchenie-2026',N'published',1),
  (56,N'retro-vesna-2026',6,2,N'Ретро Весна 2026',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/retro-vesna-2026',N'published',2),
  (57,N'den-svyatogo-valentina-2026',6,2,N'День святого Валентина 2026',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/den-svyatogo-valentina-2026',N'published',3),
  (58,N'letnij-festival',6,2,N'Летний фестиваль 2024',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/letnij-festival',N'published',4),
  (59,N'prazdnik-vesny',6,2,N'Праздник весны 2024',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/prazdnik-vesny',N'published',5),
  (60,N'letnyaya-vecherinka',6,2,N'Летняя вечеринка 2025',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/letnyaya-vecherinka',N'published',6),
  (61,N'zimnij-ivent',6,2,N'Зимний ивент 2024',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/zimnij-ivent',N'published',7),
  (62,N'rejdy',7,2,N'Рейды',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/rejdy',N'published',0),
  (63,N'vojna-za-airdrop',7,2,N'Война за воздушный груз',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/vojna-za-airdrop',N'published',1),
  (64,N'zahvata-cehov-dilerov',7,2,N'Захват цехов',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/zahvata-cehov-dilerov',N'published',2),
  (65,N'zahvat-dilerov',7,2,N'Захват дилеров',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/zahvat-dilerov',N'published',3),
  (66,N'ograblenie-biznesa',7,2,N'Ограбление бизнеса',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ograblenie-biznesa',N'published',4),
  (67,N'ograblenie-banka',7,2,N'Ограбление банка',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ograblenie-banka',N'published',5),
  (68,N'frakciya-wn',8,2,N'Фракция WN (Новостное агентство)',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-wn',N'published',0),
  (69,N'frakciya-ems',8,2,N'Фракция EMS (Медслужба)',N'Медицинская спасательная служба помогает игрокам в больницах и на вызовах и выдаёт медицинские справки.',N'Медицинская спасательная служба (EMS) работает в Лос-Сантосе, Палето-Бэй и Сэнди-Шорсе: помогает игрокам в больницах и реанимирует пострадавших на вызовах.

## Медицинские справки

Для вступления в любую государственную организацию нужны справки о физическом и психическом здоровье. Они выдаются после небольшого ролевого обследования. Стоимость фиксирована: 2 500 $ — справка о физическом здоровье, 5 000 $ — о психическом.

## Задачи и обязанности

- медицинская помощь в больницах;
- первая помощь на вызовах;
- диагностика заболеваний и вакцинация;
- выдача медицинских справок;
- медицинские проверки государственных фракций.

## Лечение и вакцинация

Врач диагностирует заболевание через меню взаимодействий. Если есть нужное лекарство, пациента можно вакцинировать: после мини-игры он вылечивается и получает иммунитет ко всем болезням на 5 часов.

## Больницы

В больницах Лос-Сантоса, Сэнди-Шорса и Палето-Бэй склад и гардероб находятся на первом этаже, там же NPC назначают бесплатное лечение.',NULL,115286,5,3,N'2026-08-26',N'https://wiki.majestic-rp.ru/ru/posts/frakciya-ems',N'published',1),
  (70,N'frakciya-gov',8,2,N'Фракция GOV (Правительство)',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-gov',N'published',2),
  (71,N'frakciya-fib',8,2,N'Фракция FIB (ФБР)',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-fib',N'published',3),
  (72,N'frakciya-lscsd',8,2,N'Фракция LSCSD (Шерифы)',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-lscsd',N'published',4),
  (73,N'frakciya-lspd',8,2,N'Фракция LSPD (Полиция)',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-lspd',N'published',5),
  (74,N'frakciya-sang',8,2,N'Фракция SANG (Армия)',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/frakciya-sang',N'published',6),
  (75,N'poimka-i-arest-prestupnikov',8,2,N'Поимка и арест преступников',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/poimka-i-arest-prestupnikov',N'published',7),
  (76,N'postavki-materialov',8,2,N'Поставки материалов',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/postavki-materialov',N'published',8),
  (77,N'ustanovka-kamer',8,2,N'Установка камер DMV',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ustanovka-kamer',N'published',9),
  (78,N'baza-dannyh',8,2,N'База данных',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/baza-dannyh',N'published',10),
  (79,N'udostovereniya',8,2,N'Удостоверения',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/udostovereniya',N'published',11),
  (80,N'sistema-vyzovov',8,2,N'Система вызовов',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/sistema-vyzovov',N'published',12),
  (81,N'obshaya-informaciya',8,2,N'Общая информация',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/obshaya-informaciya',N'published',13),
  (82,N'sistema-otdelov',8,2,N'Система отделов',N'Система отделов — механизм управления составом государственных и криминальных структур, а также семей.',N'Система отделов — механизм управления составом государственных и криминальных структур, а также семей. По правилам проекта сотрудники государственных организаций обязаны состоять в отделе (п. 1.22.2 правил государственных организаций).

## Настройка отделов

Чтобы открыть настройку, выберите любого сотрудника в коллегии: планшет → «Фракция» → «Коллегия». В правом верхнем углу открывшегося меню нажмите «Изменить отдел».

В меню доступны две функции: создать отдел и выдать отдел игроку. Назначить отдел самому себе нельзя.

## Назначение отдела сотруднику

Выберите отдел из выпадающего списка и укажите комментарий с причиной назначения. Оскорбительные и нецензурные формулировки в комментариях запрещены и наказываются.

## Создание и удаление отдела

- Создание: введите название отдела вверху меню и нажмите «+» — отдел сразу появится в общем списке.
- Удаление: в блоке «Выбор отдела» нажмите на корзину рядом с нужным отделом и подтвердите действие.

> В этом приложении те же правила реализованы на странице «Панель лидера».',N'Новое',2177,0,1,N'2026-09-24',N'https://wiki.majestic-rp.ru/ru/posts/sistema-otdelov',N'published',14),
  (83,N'nabory',8,2,N'Быстрые наборы',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',N'Обновлено',0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/nabory',N'published',15),
  (84,N'sluzhebnyj-avtoservis',8,2,N'Служебный автосервис',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',N'Обновлено',0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/sluzhebnyj-avtoservis',N'published',16),
  (85,N'unichtozhenie-kamer',9,2,N'Уничтожение камер DMV',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/unichtozhenie-kamer',N'published',0),
  (86,N'ogrableniya-i-pohisheniya',9,2,N'Ограбления и похищения',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ogrableniya-i-pohisheniya',N'published',1),
  (87,N'vyrashivanie-green',9,2,N'Выращивание Green',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/vyrashivanie-green',N'published',2),
  (88,N'sklad-organizacii',10,2,N'Склад организации',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/sklad-organizacii',N'published',0),
  (89,N'ofis-organizacii',10,2,N'Офис организации',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/ofis-organizacii',N'published',1),
  (90,N'upravlenie-organizaciej',10,2,N'Управление организацией',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/upravlenie-organizaciej',N'published',2),
  (91,N'sozdanie-organizacii',10,2,N'Создание организации',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/sozdanie-organizacii',N'published',3),
  (92,N'vliyanie',10,2,N'Влияние',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',N'Новое',0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/vliyanie',N'published',4),
  (93,N'masterskaya',11,2,N'Мастерская',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/masterskaya',N'published',0),
  (94,N'sistema-videonablyudeniya',12,2,N'Система видеонаблюдения DMV',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/sistema-videonablyudeniya',N'published',0),
  (95,N'shtrafstoyanka',12,2,N'Штрафстоянка',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/shtrafstoyanka',N'published',1),
  (96,N'registraciya-transporta',12,2,N'Регистрация транспорта',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/registraciya-transporta',N'published',2),
  (97,N'transport-3',12,2,N'Всё о транспорте',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/transport-3',N'published',3),
  (98,N'chip-tyuning',12,2,N'Дрифт-чип и нитро',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/chip-tyuning',N'published',4),
  (99,N'bankomat',13,2,N'Банкомат',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/bankomat',N'published',0),
  (100,N'magazin-odezhdy',13,2,N'Магазин одежды',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/magazin-odezhdy',N'published',1);
INSERT INTO dbo.guides ([id],[slug],[category_id],[author_id],[title],[summary],[body],[badge],[views],[likes],[reading_minutes],[published_at],[source_url],[status],[sort_order]) VALUES
  (101,N'avtosalon',13,2,N'Автосалон',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/avtosalon',N'published',2),
  (102,N'oruzhejnyj-magazin',13,2,N'Оружейный магазин',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/oruzhejnyj-magazin',N'published',3),
  (103,N'barbershop',13,2,N'Барбершоп',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/barbershop',N'published',4),
  (104,N'magazin-247',13,2,N'Магазин 24/7',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/magazin-247',N'published',5),
  (105,N'tatu-salon',13,2,N'Тату-салон',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/tatu-salon',N'published',6),
  (106,N'avtomojka',13,2,N'Автомойка',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/avtomojka',N'published',7),
  (107,N'avtomasterskaya',13,2,N'Автомастерская',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/avtomasterskaya',N'published',8),
  (108,N'tyuning-salon',13,2,N'Тюнинг-салон',NULL,N'Подробное описание этой статьи пока не перенесено в приложение. Актуальный текст доступен на Majestic Вики (ссылка в блоке «Источник»).',NULL,0,0,1,NULL,N'https://wiki.majestic-rp.ru/ru/posts/tyuning-salon',N'published',9),
  (109,N'vse-o-biznesah',13,2,N'Всё о бизнесах',N'Общие правила покупки, управления, налогов и продажи бизнеса.',N'Бизнес — имущество игрока, которое позволяет продавать товары или услуги и получать выручку. Государственная стоимость и номер каждого объекта указаны в таблице бизнесов.

## Как работает бизнес

Владелец поддерживает ассортимент, выставляет цены и вовремя пополняет товары или материалы. Статистика показывает, какие позиции продаются лучше. Финансы, закупки, заказы и налог собраны в приложении «Мой бизнес» на планшете.

## Как приобрести бизнес

- купить объявление в разделе «Бизнес» на маркетплейсе;
- выиграть аукцион маркетплейса;
- купить бизнес у другого игрока через функционал сервера.

В объявлении видны расположение и доход за последние сутки, месяц и год. После покупки бизнес нужно забрать на маркетплейсе.

## Активность владельца

Владеть имуществом без игровой активности запрещено. Нужно играть не менее 1–2 часов в день; минимум — 4 часа в неделю и 30 часов в месяц. Налоги, оплата заказов и AFK активностью не считаются. При недостатке активности администрация сначала выдаёт предупреждение, после него есть 15 дней, чтобы вернуться в игру или продать имущество.

## Ограничение на количество бизнесов

На одном аккаунте разрешён не более одного бизнеса. Банкоматы бизнесами не считаются. За нарушение предусмотрено изъятие бизнесов.

## Касса и счёт бизнеса

У бизнеса два баланса: при оплате наличными деньги попадают в кассу, при оплате картой — на счёт. При выводе средства из кассы становятся наличными персонажа, а со счёта — переводятся на его банковский счёт.

## Налог

Налог оплачивается в приложении «Мой бизнес»; можно выбрать, за сколько дней вносить платёж.

## Продажа государству

Продать бизнес государству можно через метку доллара возле объекта. Удерживается 25 % государственной стоимости, владелец получает 75 %. Продажа другому игроку обычно выгоднее.

> Эти правила используются в калькуляторе окупаемости: он показывает, сколько вернётся при продаже государству.',NULL,162363,1,3,N'2026-09-15',N'https://wiki.majestic-rp.ru/ru/posts/vse-o-biznesah',N'published',10);
SET IDENTITY_INSERT dbo.guides OFF;

-- jobs: 23 строк
SET IDENTITY_INSERT dbo.jobs ON;
INSERT INTO dbo.jobs ([id],[name],[min_level],[prerequisite],[is_legal],[guide_slug]) VALUES
  (1,N'Шахтёр',1,NULL,1,N'shahter'),
  (2,N'Строитель',1,NULL,1,N'stroitel'),
  (3,N'Собиратель',1,NULL,1,N'sobiratel'),
  (4,N'Повар',2,NULL,1,N'kulinariya'),
  (5,N'Рыбак',2,NULL,1,N'rybak'),
  (6,N'Таксист',2,N'Шахтёр / Строитель',1,N'taksist'),
  (7,N'Кладоискатель',2,N'Шахтёр / Строитель',1,N'klady-2'),
  (8,N'Мусорщик',3,N'Рыбак / Кладоискатель',1,N'musorshik'),
  (9,N'Фермер',3,N'Рыбак / Кладоискатель',1,N'fermer'),
  (10,N'Грибник',4,N'Мусорщик / Фермер',1,N'gribnik'),
  (11,N'Охотник',5,N'Закладчик / Грибник',1,N'ohota'),
  (12,N'Карьерщик',5,N'Закладчик / Грибник',1,N'karershik'),
  (13,N'Водитель автобуса',5,N'Закладчик / Грибник',1,N'voditel-avtobusa'),
  (14,N'Лесоруб',6,N'Карьерщик / Водитель автобуса',1,N'lesorub'),
  (15,N'Почтальон',7,N'Лесоруб / Сыщик',1,N'pochtalon'),
  (16,N'Электрик',8,N'Почтальон / Грабитель домов',1,N'elektrik'),
  (17,N'Инкассатор',9,N'Угонщик / Электрик',1,N'inkassator'),
  (18,N'Пожарный',9,N'Угонщик / Электрик',1,N'pozharnyj'),
  (19,N'Дальнобойщик',10,N'Пожарный / Инкассатор',1,N'dalnobojshik'),
  (20,N'Закладчик',4,N'Фермер / Мусорщик',0,N'zakladchik'),
  (21,N'Сыщик',6,N'Водитель автобуса / Карьерщик',0,N'tajniki'),
  (22,N'Грабитель домов',7,N'Лесоруб / Сыщик',0,N'ograblenie-domov'),
  (23,N'Угонщик',8,N'Почтальон / Грабитель домов',0,N'ugon-avto');
SET IDENTITY_INSERT dbo.jobs OFF;

-- events: 4 строк
SET IDENTITY_INSERT dbo.events ON;
INSERT INTO dbo.events ([id],[title],[kind],[period_label],[description],[guide_id],[created_by]) VALUES
  (1,N'Вне кампуса Невермора 2026',N'thematic',N'2026',N'Тематическое системное мероприятие проекта.',54,NULL),
  (2,N'Летнее приключение 2026',N'thematic',N'Лето 2026',N'Тематическое системное мероприятие проекта.',55,NULL),
  (3,N'Ретро Весна 2026',N'thematic',N'Весна 2026',N'Тематическое системное мероприятие проекта.',56,NULL),
  (4,N'Семейные войны',N'war',N'Постоянно',N'Сражения организаций за контроль зон: история захватов, рейтинг и карта контроля территорий.',NULL,NULL);
SET IDENTITY_INSERT dbo.events OFF;

-- user_events: 3 строк
INSERT INTO dbo.user_events ([user_id],[event_id]) VALUES
  (4,1),
  (4,4),
  (5,2);

GO

-- Проверка: число строк в таблицах
SELECT t.name AS [table], SUM(p.rows) AS [rows] FROM sys.tables t JOIN sys.partitions p ON p.object_id=t.object_id AND p.index_id IN (0,1) GROUP BY t.name ORDER BY t.name;
GO
