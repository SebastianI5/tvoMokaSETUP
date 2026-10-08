#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/.env" 2>/dev/null || true

USER_NAME="${POSTGRES_USER:-tvomoka}"
DB_NAME="${POSTGRES_DB:-tvomoka}"
CONTAINER="${POSTGRES_CONTAINER:-tvomoka-postgres}"

echo "Waiting for Postgres ($CONTAINER)..."
for i in $(seq 1 60); do
  if docker exec "$CONTAINER" pg_isready -U "$USER_NAME" -d "$DB_NAME" >/dev/null 2>&1; then
    echo "Postgres is ready."
    exit 0
  fi
  sleep 1
done

echo "Postgres did not become ready in time." >&2
exit 1
