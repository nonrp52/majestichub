-- Majestic Hub: реляционная схема (SQLite 3, локальная разработка и тесты). Запуск: npm run db:init
-- Справочные данные (серверы, категории и статьи вики, фракции, цены каталога) взяты с wiki.majestic-rp.ru.
PRAGMA foreign_keys = ON;

CREATE TABLE users (
  id            INTEGER PRIMARY KEY AUTOINCREMENT,
  username      TEXT NOT NULL UNIQUE,
  email         TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  role          TEXT NOT NULL DEFAULT 'player'
                CHECK (role IN ('player','leader','moderator','admin')),
  created_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE servers (                       -- игровые серверы проекта
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  name       TEXT NOT NULL UNIQUE,
  online     INTEGER NOT NULL DEFAULT 0 CHECK (online >= 0),
  opened_at  TEXT,
  icon_path  TEXT,                          -- путь к картинке в хранилище (Supabase Storage)
  updated_at TEXT NOT NULL DEFAULT (date('now'))
);

CREATE TABLE site_images (                   -- картинки сайта в хранилище: логотип, иллюстрации
  key  TEXT PRIMARY KEY,
  path TEXT NOT NULL,
  alt  TEXT NOT NULL DEFAULT ''
);

CREATE TABLE organizations (                 -- государственные фракции
  id            INTEGER PRIMARY KEY AUTOINCREMENT,
  slug          TEXT NOT NULL UNIQUE,
  short_name    TEXT NOT NULL UNIQUE,
  name          TEXT NOT NULL,
  type          TEXT NOT NULL CHECK (type IN ('Госструктура','Деловая','Медицина','Другое')),
  description   TEXT NOT NULL,
  requirements  TEXT NOT NULL,
  is_recruiting INTEGER NOT NULL DEFAULT 1 CHECK (is_recruiting IN (0,1)),
  requires_certs INTEGER NOT NULL DEFAULT 1 CHECK (requires_certs IN (0,1)),
  leader_id     INTEGER REFERENCES users(id) ON DELETE SET NULL,
  source_url    TEXT
);

CREATE TABLE departments (                   -- отделы внутри организации
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  UNIQUE (organization_id, name)
);

CREATE TABLE characters (
  id                 INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id            INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  server_id          INTEGER NOT NULL REFERENCES servers(id) ON DELETE RESTRICT,
  name               TEXT NOT NULL,
  age                INTEGER NOT NULL CHECK (age BETWEEN 18 AND 90),
  level              INTEGER NOT NULL DEFAULT 1 CHECK (level >= 1),
  bio                TEXT,
  has_physical_cert  INTEGER NOT NULL DEFAULT 0 CHECK (has_physical_cert IN (0,1)),
  has_mental_cert    INTEGER NOT NULL DEFAULT 0 CHECK (has_mental_cert IN (0,1)),
  UNIQUE (user_id, name)
);

CREATE TABLE memberships (                   -- членство персонажа в организации и отделе
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  character_id    INTEGER NOT NULL UNIQUE REFERENCES characters(id) ON DELETE CASCADE,
  organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  department_id   INTEGER REFERENCES departments(id) ON DELETE SET NULL,
  assign_comment  TEXT,
  assigned_by     INTEGER REFERENCES users(id) ON DELETE SET NULL,
  joined_at       TEXT NOT NULL DEFAULT (date('now'))
);

CREATE TABLE applications (
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  character_id    INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
  organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  message         TEXT NOT NULL,
  status          TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending','accepted','rejected','revision')),
  created_at      TEXT NOT NULL DEFAULT (datetime('now')),
  decided_at      TEXT,
  UNIQUE (character_id, organization_id)
);

CREATE TABLE catalog_categories (
  id   INTEGER PRIMARY KEY AUTOINCREMENT,
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL UNIQUE
);

CREATE TABLE catalog_items (
  id               INTEGER PRIMARY KEY AUTOINCREMENT,
  category_id      INTEGER NOT NULL REFERENCES catalog_categories(id) ON DELETE RESTRICT,
  name             TEXT NOT NULL,
  subtype          TEXT NOT NULL,              -- тип бизнеса или класс транспорта
  price            INTEGER NOT NULL CHECK (price > 0),   -- государственная стоимость
  details          TEXT,
  price_updated_at TEXT NOT NULL DEFAULT (date('now')),
  UNIQUE (category_id, name)
);

CREATE TABLE properties (
  id             INTEGER PRIMARY KEY AUTOINCREMENT,
  character_id   INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
  item_id        INTEGER NOT NULL REFERENCES catalog_items(id) ON DELETE RESTRICT,
  purchase_price INTEGER NOT NULL CHECK (purchase_price > 0),
  purchased_at   TEXT NOT NULL DEFAULT (date('now'))
);

CREATE TABLE transactions (
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
  kind         TEXT NOT NULL CHECK (kind IN ('income','expense')),
  amount       INTEGER NOT NULL CHECK (amount > 0),
  note         TEXT,
  created_at   TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE calculations (
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id         INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  item_id         INTEGER REFERENCES catalog_items(id) ON DELETE SET NULL,
  investment      INTEGER NOT NULL CHECK (investment > 0),
  income_per_day  INTEGER NOT NULL CHECK (income_per_day >= 0),
  expense_per_day INTEGER NOT NULL CHECK (expense_per_day >= 0),
  payback_days    INTEGER NOT NULL CHECK (payback_days > 0),
  created_at      TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE guide_categories (              -- категории вики
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  emoji      TEXT NOT NULL,
  name       TEXT NOT NULL UNIQUE,
  subtitle   TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE guides (                        -- статьи вики
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  slug            TEXT NOT NULL UNIQUE,
  category_id     INTEGER NOT NULL REFERENCES guide_categories(id) ON DELETE RESTRICT,
  author_id       INTEGER REFERENCES users(id) ON DELETE SET NULL,
  title           TEXT NOT NULL,
  summary         TEXT,
  body            TEXT NOT NULL,
  badge           TEXT CHECK (badge IN ('Новое','Обновлено')),
  views           INTEGER NOT NULL DEFAULT 0 CHECK (views >= 0),
  likes           INTEGER NOT NULL DEFAULT 0 CHECK (likes >= 0),
  reading_minutes INTEGER NOT NULL DEFAULT 1 CHECK (reading_minutes >= 1),
  published_at    TEXT,
  source_url      TEXT,
  status          TEXT NOT NULL DEFAULT 'published' CHECK (status IN ('draft','published')),
  sort_order      INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE jobs (                          -- работы и условия доступа
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  name         TEXT NOT NULL UNIQUE,
  min_level    INTEGER NOT NULL CHECK (min_level >= 1),
  prerequisite TEXT,                        -- работы, 2 ранг которых заменяет уровень
  is_legal     INTEGER NOT NULL CHECK (is_legal IN (0,1)),
  guide_slug   TEXT
);

CREATE TABLE events (                        -- тематические события и механики
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  title        TEXT NOT NULL UNIQUE,
  kind         TEXT NOT NULL CHECK (kind IN ('thematic','war','update','event')),
  period_label TEXT NOT NULL,
  description  TEXT,
  guide_id     INTEGER REFERENCES guides(id) ON DELETE SET NULL,
  created_by   INTEGER REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE user_events (                   -- события, за которыми следит игрок (связь M:N)
  user_id  INTEGER NOT NULL REFERENCES users(id)  ON DELETE CASCADE,
  event_id INTEGER NOT NULL REFERENCES events(id) ON DELETE CASCADE,
  PRIMARY KEY (user_id, event_id)
);

CREATE INDEX idx_characters_user   ON characters(user_id);
CREATE INDEX idx_items_category    ON catalog_items(category_id, subtype);
CREATE INDEX idx_applications_org  ON applications(organization_id, status);
CREATE INDEX idx_guides_category   ON guides(category_id, sort_order);
CREATE INDEX idx_departments_org   ON departments(organization_id);
CREATE INDEX idx_memberships_org   ON memberships(organization_id);
