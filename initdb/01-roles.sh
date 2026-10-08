#!/bin/sh
# Creates the database roles that make row-level security effective.
#
# RLS does not apply to a superuser, and applies to a table's owner only when
# the table is declared FORCE ROW LEVEL SECURITY. The bootstrap user Postgres
# creates from POSTGRES_USER is both, so an application connecting as that user
# would bypass every policy. Three roles separate the concerns:
#
#   <bootstrap>     superuser, used only to create the others
#   *_owner         owns the schema; runs migrations and the seed
#   *_app           the runtime connection: no ownership, no BYPASSRLS
#
# Idempotent, so it can be re-run on an existing volume. Container init scripts
# only run when the data directory is empty, which is why `make db-bootstrap`
# exists for databases that already have one.
set -e

APP_USER="${POSTGRES_APP_USER:-tvomoka_app}"
APP_PASSWORD="${POSTGRES_APP_PASSWORD:-tvomoka_app}"
OWNER_USER="${POSTGRES_OWNER_USER:-tvomoka_owner}"
OWNER_PASSWORD="${POSTGRES_OWNER_PASSWORD:-tvomoka_owner}"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<EOSQL
DO \$\$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '${OWNER_USER}') THEN
    CREATE ROLE "${OWNER_USER}" LOGIN PASSWORD '${OWNER_PASSWORD}';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '${APP_USER}') THEN
    -- NOBYPASSRLS is the point of this role; NOINHERIT keeps it from picking
    -- up privileges through future group membership.
    CREATE ROLE "${APP_USER}" LOGIN PASSWORD '${APP_PASSWORD}'
      NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS NOINHERIT;
  END IF;
END
\$\$;

ALTER SCHEMA public OWNER TO "${OWNER_USER}";

-- Hand over any tables created before this script ran. Without it, migrations
-- executed as the owner role fail on tables the bootstrap user still owns —
-- the first thing an existing installation hits after adopting RLS.
DO \$\$
DECLARE t record;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'public' LOOP
    EXECUTE format('ALTER TABLE public.%I OWNER TO %I', t.tablename, '${OWNER_USER}');
  END LOOP;
  FOR t IN SELECT sequencename FROM pg_sequences WHERE schemaname = 'public' LOOP
    EXECUTE format('ALTER SEQUENCE public.%I OWNER TO %I', t.sequencename, '${OWNER_USER}');
  END LOOP;
END
\$\$;
GRANT CONNECT ON DATABASE "${POSTGRES_DB}" TO "${APP_USER}", "${OWNER_USER}";
-- The owner runs migrations, which create tables and the `app` schema.
GRANT CREATE ON DATABASE "${POSTGRES_DB}" TO "${OWNER_USER}";
GRANT USAGE ON SCHEMA public TO "${APP_USER}";

-- Existing objects, for a database bootstrapped before this script.
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO "${APP_USER}";
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO "${APP_USER}";

-- Anything the owner creates later: without this, every table added by a
-- future migration would be invisible to the application.
ALTER DEFAULT PRIVILEGES FOR ROLE "${OWNER_USER}" IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO "${APP_USER}";
ALTER DEFAULT PRIVILEGES FOR ROLE "${OWNER_USER}" IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO "${APP_USER}";
EOSQL

echo "Database roles ready: ${OWNER_USER} (owner), ${APP_USER} (runtime, NOBYPASSRLS)"
