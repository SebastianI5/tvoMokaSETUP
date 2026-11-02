# Production on one host

This is the path that exists today: Docker Compose, TLS ended by a proxy you run on the same machine, database and Redis kept off the public network. Helm and Kustomize are not in this repository.

The images are built from the sibling clones `tvoMokaBE` and `tvoMokaFE`. `LocalStorageAdapter` keeps uploads in process memory; do not ship a feature that stores files until that adapter is replaced.

## Layout

```
parent/
├── tvoMokaBE/
├── tvoMokaFE/
└── tvoMokaSETUP/          ← run the commands here
    └── deploy/
        ├── docker-compose.prod.yml
        └── .env.example
```

## Bring it up

1. Put a TLS proxy (Caddy, nginx, Traefik) on the host. It should forward the public API host to `127.0.0.1:3000` and the public web host to `127.0.0.1:8080`. The compose file binds only to loopback.
2. Copy the example and replace every value, including the database passwords and `HEALTH_READY_TOKEN`:

   ```bash
   cp deploy/.env.example deploy/.env
   ```

   `JWT_ACCESS_SECRET` and `JWT_REFRESH_SECRET` in the example are refused when the API starts (`ALLOW_WEAK_SECRETS` is false). `APP_PUBLIC_URL`, `PUBLIC_API_URL` and `CORS_ORIGIN` must be the `https://` origins the browser uses. `COOKIE_SECURE=true` requires that HTTPS.
3. Point `MAIL_HOST` at a real SMTP server. This file does not start Mailpit.
4. Start:

   ```bash
   docker compose --env-file deploy/.env -f deploy/docker-compose.prod.yml up -d --build
   ```

   The API container runs migrations, then the server. `SEED_ON_BOOT` is forced off. Create the first company from the public register page, or run the backend seed once from a trusted shell with `SEED_OWNER_PASSWORD` and `SEED_ROOT_PASSWORD` set to values you choose. The image exits if the published default `ChangeMe123!` is used under `NODE_ENV=production`.
5. Readiness is `GET /health/ready` with header `x-health-token: $HEALTH_READY_TOKEN`. Liveness is `GET /health` and stays public.

`deploy/.env` is gitignored. `deploy/.env.example` is the only env file that belongs in git.

## What this file does not do

- It does not publish Postgres or Redis.
- It does not turn on Swagger.
- It does not issue certificates. Without the proxy in step 1, the ports on loopback are only reachable from the host.
- It does not persist uploads. The storage adapter is in memory.
