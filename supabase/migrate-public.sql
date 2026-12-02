-- Однократный перенос старой PostgreSQL-схемы Majestic Hub.
CREATE SCHEMA majestic_hub;
REVOKE ALL ON SCHEMA majestic_hub FROM PUBLIC;
ALTER TABLE public.users SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.servers SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.servers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.site_images SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.site_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.organizations SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.departments SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.characters SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.characters ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.memberships SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.applications SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.catalog_categories SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.catalog_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.catalog_items SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.catalog_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.properties SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.properties ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.calculations SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.calculations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guide_categories SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.guide_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guides SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.guides ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.jobs SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.events SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_events SET SCHEMA majestic_hub;
ALTER TABLE majestic_hub.user_events ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE role_name text;
BEGIN
  FOREACH role_name IN ARRAY ARRAY['anon', 'authenticated', 'service_role']
  LOOP
    IF EXISTS (SELECT FROM pg_roles WHERE rolname = role_name) THEN
      EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA majestic_hub FROM %I', role_name);
      EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA majestic_hub FROM %I', role_name);
    END IF;
  END LOOP;
END $$;
REVOKE ALL ON ALL TABLES IN SCHEMA majestic_hub FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA majestic_hub FROM PUBLIC;
