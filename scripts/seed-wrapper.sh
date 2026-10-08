#!/usr/bin/env bash
set -euo pipefail

BE_DIR="$(cd "$(dirname "$0")/../../tvoMokaBE" && pwd)"

if [[ ! -d "$BE_DIR" ]]; then
  echo "Expected sibling repo at $BE_DIR" >&2
  exit 1
fi

if [[ ! -f "$BE_DIR/.env" ]]; then
  echo "Missing $BE_DIR/.env — copy from tvoMokaBE/.env.example and set DB_HOST=localhost DB_PORT=5433 (SETUP Postgres host port)." >&2
  exit 1
fi

cd "$BE_DIR"
npm run seed
