.PHONY: setup db up down api web logs psql migrate test typecheck reset

# Runs natively on macOS: Homebrew Postgres 16, Python 3.12 in api/.venv, Node 20.
# No Docker or VM. compose.yml is still in the repo but nothing here uses it.

PG      := /opt/homebrew/opt/postgresql@16/bin
PY      := api/.venv/bin/python
RUN     := .run
DB_USER := b2b
DB_PASS := b2b
DB_NAME := b2bdash

# The database is always the local one, set here explicitly. Settings also read
# .env, which may still carry a Supabase DATABASE_URL; a real environment
# variable wins over .env, so that line can never point a local run elsewhere.
LOCAL_DB := postgresql://$(DB_USER):$(DB_PASS)@localhost:5432/$(DB_NAME)

export DATABASE_URL := $(LOCAL_DB)
export STORAGE_BACKEND := local
export AUTH_REQUIRED := false
export VITE_AUTH_REQUIRED := false
export DASHBOARDS_DIR := $(CURDIR)/dashboards
export SOURCES_FILE := $(CURDIR)/sources/sources.yaml
export UPLOAD_DIR := $(CURDIR)/data/uploads
export GOOGLE_SERVICE_ACCOUNT_FILE := $(CURDIR)/secrets/google-service-account.json
export PYTHONPATH := $(CURDIR)/api
export PGPASSWORD := $(DB_PASS)

UVICORN := $(PY) -m uvicorn app.main:app --app-dir api --host 127.0.0.1 --port 8000 \
           --reload --reload-dir api --reload-dir dashboards --reload-dir sources

setup:         ## one-time: Postgres 16, Python 3.12 venv, web packages, role + database
	brew list postgresql@16 >/dev/null 2>&1 || brew install postgresql@16
	brew services start postgresql@16
	uv venv api/.venv --python 3.12 --allow-existing
	uv pip install --python $(PY) -r api/requirements.txt
	cd web && npm ci
	@sleep 2
	$(PG)/psql -d postgres -tAc "select 1 from pg_roles where rolname='$(DB_USER)'" | grep -q 1 \
	  || $(PG)/psql -d postgres -c "create role $(DB_USER) login password '$(DB_PASS)' createdb"
	$(PG)/psql -d postgres -tAc "select 1 from pg_database where datname='$(DB_NAME)'" | grep -q 1 \
	  || $(PG)/createdb -O $(DB_USER) $(DB_NAME)

db:            ## start Postgres (also starts at login once setup has run)
	brew services start postgresql@16

up: db         ## start api + web in the background; logs in .run/
	@mkdir -p $(RUN)
	@$(MAKE) --no-print-directory down >/dev/null 2>&1 || true
	@nohup $(UVICORN) > $(RUN)/api.log 2>&1 & echo $$! > $(RUN)/api.pid
	@cd web && nohup npm run dev -- --host 127.0.0.1 > ../$(RUN)/web.log 2>&1 & echo $$! > $(RUN)/web.pid
	@echo "app  http://localhost:5173"
	@echo "api  http://localhost:8000/docs"

down:          ## stop api + web (Postgres keeps running; brew services stop postgresql@16 to stop it)
	-@for s in api web; do f=$(RUN)/$$s.pid; [ -f $$f ] && pkill -P $$(cat $$f) 2>/dev/null; [ -f $$f ] && kill $$(cat $$f) 2>/dev/null; rm -f $$f; done; true

api:           ## api in the foreground
	$(UVICORN)

web:           ## web in the foreground
	cd web && npm run dev -- --host 127.0.0.1

logs:
	tail -f $(RUN)/api.log

psql:
	$(PG)/psql -h localhost -U $(DB_USER) -d $(DB_NAME)

migrate:       ## apply core + every dashboard migration
	$(PY) -m app.migrate

reset:         ## drop the database and start clean (migrations run on the next API start)
	$(PG)/dropdb -h localhost -U $(DB_USER) --if-exists $(DB_NAME)
	$(PG)/createdb -h localhost -U $(DB_USER) $(DB_NAME)

# --import-mode=importlib: two dashboards may both ship tests/test_ingest.py,
# and the default import mode resolves them to the same module name and refuses
# to collect the second. This keeps a new dashboard from having to invent a
# unique basename for every test file it writes.
test:          ## always against the local database, never the linked project
	PYTHONPATH="$(CURDIR)/api:$(CURDIR)/api/tests" $(PY) -m pytest api/tests dashboards -q --import-mode=importlib

typecheck:     ## tsc over the frontend
	cd web && npx tsc -b --noEmit
