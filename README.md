# tvoMokaSETUP — day-0 onboarding for tvoMOKA

This is the entrance if you bookmark one repository. Clone the three siblings into one parent directory:

```bash
git clone https://github.com/SebastianI5/tvoMokaBE.git
git clone https://github.com/SebastianI5/tvoMokaFE.git
git clone https://github.com/SebastianI5/tvoMokaSETUP.git
```

tvoMOKA is a multi-tenant shell (auth, RBAC, audit, platform console). It does not include CRM objects. Uploads are in memory until `LocalStorageAdapter` is replaced. One user, one company, email unique globally — see `tvoMokaBE/docs/adr/0004-multi-tenancy.md`.

Production on one host: [deploy/README.md](deploy/README.md). `make prod-config` only checks that the production compose interpolates.

## Layout (sibling clones required)

```
tvoMOKA/
├── tvoMokaBE/
├── tvoMokaFE/
└── tvoMokaSETUP/   ← you are here
```

## Prerequisites

- Docker + Docker Compose v2
- Node.js 22+
- npm

## Quick start (host-dev apps)

```bash
cp .env.example .env
make deps          # Postgres :5433, Redis :6380, Mailpit :1025/:8025
# In another terminal:
cd ../tvoMokaBE && cp .env.example .env && npm run migration:run && npm run seed && npm run start:dev
# In another terminal:
cd ../tvoMokaFE && npm start
```

- API: http://localhost:3000
- Web: http://localhost:4200
- Mailpit UI: http://localhost:8025
- Swagger: http://localhost:3000/docs (host-dev only unless `ENABLE_SWAGGER=true`; Docker apps default has Swagger off)

Default host ports avoid common local conflicts: **Postgres 5433**, **Redis 6380**.

Host seed (`make seed`) requires **`../tvoMokaBE/.env`** with `DB_HOST=localhost` and `DB_PORT=5433`.

Default owner after seed: `owner@tvomoka.local` / `ChangeMe123!` (local/dev only).

## Full container smoke (`make up-apps`)

```bash
cp .env.example .env
# Edit JWT secrets if desired; keep ALLOW_WEAK_SECRETS=true for local HTTP smoke only
make up-apps
```

### First boot (pick one)

**A — Seed inside Docker (once)**

1. Set a **strong** `SEED_OWNER_PASSWORD` in `.env` (not `ChangeMe123!`).
2. Set `SEED_ON_BOOT=true`.
3. `docker compose -f docker-compose.yml -f docker-compose.apps.yml --profile apps up -d --force-recreate api`
4. Set `SEED_ON_BOOT=false` and keep it false.

**B — Seed from host**

1. Keep `SEED_ON_BOOT=false`.
2. Ensure `../tvoMokaBE/.env` points at `localhost:5433`.
3. `make seed`

With `NODE_ENV=production` (API container), seeding with `ChangeMe123!` **exits with a clear error** — that is intentional.

## Makefile targets

| Target | Purpose |
|--------|---------|
| `make deps` | Start Postgres, Redis, Mailpit |
| `make down` | Stop stack (including apps profile) |
| `make up-apps` | Full stack containers + first-boot reminder |
| `make seed` | Run BE seed against local DB (needs BE `.env`) |
| `make logs` | Tail compose logs |

## Production direction

App images are built in `tvoMokaBE` / `tvoMokaFE` CI. This repo owns local orchestration today and `deploy/` for future Helm/Kustomize overlays. For real prod: strong JWT secrets, `ALLOW_WEAK_SECRETS=false`, `COOKIE_SECURE=true`, `HEALTH_READY_TOKEN` set, optional `REDIS_PASSWORD`, and never publish Postgres/Redis to the public internet.
