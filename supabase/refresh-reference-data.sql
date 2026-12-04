BEGIN;

UPDATE majestic_hub.guides
SET source_url = NULL
WHERE source_url ~* '^https?://wiki[.]majestic-rp[.]ru(/|$)';

UPDATE majestic_hub.organizations
SET source_url = NULL
WHERE source_url ~* '^https?://wiki[.]majestic-rp[.]ru(/|$)';

UPDATE majestic_hub.guides
SET body = 'Подробный гайд ещё готовится.'
WHERE body LIKE 'Подробное описание этой статьи пока не перенесено в приложение.%';

UPDATE majestic_hub.servers AS s
SET online = snapshot.online, updated_at = DATE '2026-12-04'
FROM (VALUES
  ('MCL', 1),
  ('New York', 637),
  ('Washington', 545),
  ('Dallas', 538),
  ('Boston', 625),
  ('Houston', 428),
  ('Seattle', 411),
  ('Phoenix', 1314),
  ('Denver', 468),
  ('Portland', 1259),
  ('Orlando', 1744),
  ('Memphis', 2741),
  ('Detroit', 632),
  ('Chicago', 666),
  ('San Francisco', 736),
  ('Atlanta', 603),
  ('San Diego', 697),
  ('Los Angeles', 743),
  ('Miami', 611),
  ('Las Vegas', 521)
) AS snapshot(name, online)
WHERE s.name = snapshot.name AND s.updated_at <= DATE '2026-12-04';

COMMIT;
