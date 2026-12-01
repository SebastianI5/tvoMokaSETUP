# tvoMOKA

**A multi-tenant B2B SaaS foundation built with NestJS, Angular 22 and PostgreSQL.**

Every B2B product needs the same groundwork before its first real feature: companies that onboard themselves, authentication, roles and permissions, an audit trail, and a console to operate the whole platform. tvoMOKA builds that groundwork once, with the security decisions made explicit and documented, so a product can start from its first feature.

This repository is the entry point and the local stack. The code lives in **[tvoMokaBE](https://github.com/SebastianI5/tvoMokaBE)** (API) and **[tvoMokaFE](https://github.com/SebastianI5/tvoMokaFE)** (web app).

## Architecture

```mermaid
flowchart LR
    U[Browser] -->|SSR pages + SPA| FE["tvoMokaFE<br/>Angular 22 · SSR"]
    FE -->|"REST · httpOnly cookies"| BE["tvoMokaBE<br/>NestJS 11"]
    BE -->|"tenant-scoped transaction"| PG[("PostgreSQL<br/>row-level security")]
    BE --> R[("Redis<br/>rate limiting · BullMQ jobs")]
    BE --> M["SMTP<br/>Mailpit locally"]
```

## What's inside

- **Multi-tenancy:** every company is a tenant. Isolation is enforced in the services and again by Postgres row-level security, through a request-scoped transaction that carries the tenant.
- **Authentication:** JWT in httpOnly cookies, opaque refresh tokens with rotation and reuse detection, email verification, password reset, and a CSRF guard that checks the request origin.
- **Authorization:** roles mapped to permission keys, CASL policies, and one permission catalog shared by API and frontend guards.
- **Platform console:** a ROOT-only area to onboard and suspend companies and read the audit log across every tenant.
- **Compliance:** audit log, GDPR account deletion with a grace period, PII scrubbing before purge.
- **Production details:** Redis-backed rate limiting that holds across replicas, BullMQ background jobs, readiness checks, refusal of weak secrets and default credentials in production.
- **Frontend:** server-rendered marketing pages, a cookie-auth tenant app, permission guards, Transloco (en/it), PrimeNG 22.
- **Contract-first:** the OpenAPI spec is committed and CI fails when it drifts; the frontend syncs from it.
- **Day-0 stack:** Docker Compose with Postgres (RLS roles), Redis and Mailpit, plus a one-host production compose.

## Design decisions

| ADR | Decision |
|---|---|
| [0001](https://github.com/SebastianI5/tvoMokaBE/blob/main/docs/adr/0001-auth-cookies.md) | Cookie-based JWT auth, no third-party identity provider lock-in |
| [0002](https://github.com/SebastianI5/tvoMokaBE/blob/main/docs/adr/0002-rbac.md) | Full RBAC with permission keys |
| [0003](https://github.com/SebastianI5/tvoMokaBE/blob/main/docs/adr/0003-pagination.md) | Page/limit pagination, search and sorting on list endpoints |
| [0004](https://github.com/SebastianI5/tvoMokaBE/blob/main/docs/adr/0004-multi-tenancy.md) | Multi-tenancy with `company_id` and Postgres row-level security |
| [0005](https://github.com/SebastianI5/tvoMokaBE/blob/main/docs/adr/0005-platform-administration.md) | Platform administration area for operating tenants |

The [API architecture notes](https://github.com/SebastianI5/tvoMokaBE/blob/main/docs/ARCHITECTURE.md) explain the security choices in detail, including why `SameSite=lax` cookies alone were not considered enough.

## Getting started

Clone the three siblings into one parent directory:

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
