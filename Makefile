.PHONY: deps up down up-apps logs seed wait-db db-bootstrap prod-config

deps:
	@test -f .env || cp .env.example .env
	docker compose up -d
	@$(MAKE) wait-db

up: deps

down:
	docker compose -f docker-compose.yml -f docker-compose.apps.yml --profile apps down

up-apps:
	@test -f .env || cp .env.example .env
	@set -a; . ./.env; set +a; \
	  docker compose -f docker-compose.yml -f docker-compose.apps.yml --profile apps up -d --build
	@echo "Waiting for API health..."
	@set -a; . ./.env; set +a; \
	  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do \
	    curl -sf "http://localhost:$${API_PORT:-3000}/health/ready" >/dev/null && echo "API ready" && break; \
	    if [ "$$i" -eq 12 ]; then echo "API not healthy yet — check: make logs"; exit 1; fi; \
	    sleep 5; \
	  done
	@echo ""
	@echo "=== First boot checklist ==="
	@echo "1. Default SEED_ON_BOOT=false → no owner user until you seed."
	@echo "2. Docker seed: set strong SEED_OWNER_PASSWORD, SEED_ON_BOOT=true, recreate api once, then SEED_ON_BOOT=false."
	@echo "   (ChangeMe123! is refused when NODE_ENV=production — API will exit with a clear error.)"
	@echo "3. Host seed: ensure ../tvoMokaBE/.env has DB_HOST=localhost DB_PORT=5433, then: make seed"
	@echo "Login: \$SEED_OWNER_EMAIL / your password (see .env)"

logs:
	docker compose -f docker-compose.yml -f docker-compose.apps.yml --profile apps logs -f

wait-db:
	@./scripts/wait-for-db.sh

seed:
	@./scripts/seed-wrapper.sh

# Creates the owner/app database roles on a volume that already exists.
# The compose init script only runs on a fresh data directory, so an existing
# installation needs this once before row-level security can take effect.
db-bootstrap:
	@docker compose exec -T -e POSTGRES_APP_USER=$${POSTGRES_APP_USER:-tvomoka_app} \
		-e POSTGRES_APP_PASSWORD=$${POSTGRES_APP_PASSWORD:-tvomoka_app} \
		-e POSTGRES_OWNER_USER=$${POSTGRES_OWNER_USER:-tvomoka_owner} \
		-e POSTGRES_OWNER_PASSWORD=$${POSTGRES_OWNER_PASSWORD:-tvomoka_owner} \
		-e POSTGRES_USER=$${POSTGRES_USER:-tvomoka} \
		-e POSTGRES_DB=$${POSTGRES_DB:-tvomoka} \
		postgres sh /docker-entrypoint-initdb.d/01-roles.sh

# Interpolates the production compose. Copy the example first; it cannot boot
# until the JWT placeholders are replaced (the API rejects them).
prod-config:
	@test -f deploy/.env || cp deploy/.env.example deploy/.env
	docker compose --env-file deploy/.env -f deploy/docker-compose.prod.yml config >/dev/null
