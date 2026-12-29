<!-- Generated from docs/templates/README.configuration.md.erb. Edit the template, then run `make update-readmes`. -->

# Environment Variables Configuration

Recall is configured through environment variables. `.env.development.erb` is a template for development values; `bin/process-env` renders it into `.env.development` (git-ignored). Deployment and production settings come from one central file: copy the committed `.env.example` to the git-ignored `.env.local` and fill it in. The main variables read by the application are listed below.

## 📚 Table of Contents

- [Database](#database)
- [Rails & Security](#rails--security)
- [Application Host & URLs](#application-host--urls)
- [Email (Production)](#email-production)
- [Background Jobs (Solid Queue)](#background-jobs-solid-queue)
- [Health Check](#health-check)
- [Seeds](#seeds)
- [Import from the old site](#import-from-the-old-site)
- [Docker Compose](#docker-compose)
- [Testing & CI](#testing--ci)
- [Environment Files](#environment-files)

## Database

```bash
# Primary SQLite file in production. Defaults to storage/recall_production.sqlite3.
DATABASE_PATH=storage/recall_production.sqlite3
```

The cache, queue and cable SQLite files are fixed in `config/database.yml` under `storage/` (`recall_production_cache.sqlite3`, `recall_production_queue.sqlite3`, `recall_production_cable.sqlite3`, `recall_production_errors.sqlite3`). Development uses `storage/recall_development.sqlite3` and `storage/recall_development_queue.sqlite3` and `storage/recall_development_errors.sqlite3`; test uses `storage/recall_test.sqlite3` and `storage/recall_test_errors.sqlite3` with one copy per parallel worker.

There is no database server, connection URL or database user to configure. See [Database](database.md).

## Rails & Security

```bash
# Required in production
SECRET_KEY_BASE=your_production_secret

# Environment and logging
RAILS_ENV=production
RAILS_LOG_LEVEL=info          # default: info
RAILS_LOG_TO_STDOUT=true      # log to STDOUT instead of log/production.log

# Transport and runtime
FORCE_SSL=true                # config.force_ssl = true; assume_ssl is always true in production
RUBY_YJIT_ENABLE=1            # enable YJIT (set in Procfile.dev and config/deploy.yml)
PORT=3000                     # Puma port, default 3000
RAILS_MAX_THREADS=5           # Puma threads (default 3) and SQLite max_connections (default 5)
```

`SECRET_KEY_BASE` must never be committed. `.env*` files are ignored except the `*.erb` templates and the empty `.env.example`.

## Application Host & URLs

```bash
APP_HOST=irecall.dk           # default in production: irecall.dk
ALLOWED_HOSTS=www.irecall.dk  # optional; extra hostnames, comma-separated
APP_PROTOCOL=https            # default in production: https
SITE_URL=https://irecall.dk   # optional; overrides the robots.txt/sitemap URL
```

`APP_HOST` and `APP_PROTOCOL` are used for mailer URL options and for `RobotsConfig.site_url` (robots.txt and sitemap). Without `SITE_URL`, the sitemap URL is `#{APP_PROTOCOL}://#{APP_HOST}`. In production `APP_HOST` plus `ALLOWED_HOSTS` also restrict the hostnames Rails answers (`config.hosts`), and kamal-proxy serves the same list. With Docker Compose, pass the values with `docker compose --env-file .env.local`. Development defaults to `http://localhost:3000`.

## Email (Production)

Accounts are confirmed by email, so production needs a working SMTP server:

```bash
DEFAULT_FROM_EMAIL=no-reply@irecall.dk   # default: no-reply@irecall.dk
CONTACT_EMAIL=                      # shown on the privacy page; empty shows none
TURNSTILE_SITE_KEY=                 # sign-up check, see authentication.md: set both keys, or empty both to turn it off
TURNSTILE_SECRET_KEY=
SMTP_ADDRESS=                       # default: localhost
SMTP_PORT=587                       # default: 587; 465 uses TLS from the start
SMTP_DOMAIN=                        # default: APP_HOST
SMTP_USERNAME=
SMTP_PASSWORD=
```

With `SMTP_USERNAME` set, the mailer authenticates with `plain` and requires STARTTLS unless the port is 465. Delivery errors are raised in production.

## Background Jobs (Solid Queue)

See [Solid Queue Configuration](solid-queue.md) for the full process and recurring configuration.

```bash
# Run the Solid Queue supervisor inside Puma (default true in production via config/puma.rb).
SOLID_QUEUE_IN_PUMA=true

# Worker processes in config/queue.yml
JOB_CONCURRENCY=1              # default: 1

# Runtime settings (config/initializers/solid_queue.rb)
SOLID_QUEUE_SILENCE_POLLING=true     # default: true in production, false otherwise
SOLID_QUEUE_PRESERVE_FINISHED=false  # default: true in development, false otherwise
SOLID_QUEUE_CLEAR_AFTER=1            # days; default: 7 in development, 1 otherwise
SOLID_QUEUE_HEARTBEAT_INTERVAL=60    # seconds
SOLID_QUEUE_ALIVE_THRESHOLD=300      # seconds
SOLID_QUEUE_SHUTDOWN_TIMEOUT=5       # seconds
```

Set `SOLID_QUEUE_IN_PUMA=false` to run jobs in a separate `bin/jobs` process instead.

## Health Check

```bash
HEALTH_CHECK_API_KEY=choose-a-long-random-key
```

In production `/health` requires an `X-API-Key` header matching `HEALTH_CHECK_API_KEY`. With no key configured, nobody gets in (the endpoint returns `401`). `/up` is the unauthenticated Rails health check. With `APP_HOST` set, the host check also applies to `/health`, so a monitor must call it by `APP_HOST` or an `ALLOWED_HOSTS` name; `/up` is excluded.

## Seeds

```bash
SEED_ADMIN_PASSWORD='choose-a-password'
```

`bin/rails db:seed` fills an empty development database with the made-up sample (see [Seeds](database.md#seeds)). `SEED_ADMIN_PASSWORD` sets the password for its admin, `admin@irecall.dk`.

## Import from the old site

```bash
IMPORT_FILE=~/Downloads/irecall.sqlite   # default: storage/original.sqlite
```

The SQLite copy that `bin/rails db:import_old_site` reads (see [the data from the old site](database.md#the-data-from-the-old-site)). `FILE=` in the command wins. Development reads it from `.env.local`; production refuses the import.

## Docker Compose

`docker-compose.yml` runs Puma directly and passes these variables from the shell or `docker compose --env-file .env.local` to the `app` container:

```bash
HTTP_PORT=3000                 # host port mapped to container port 3000
APP_HOST=irecall.dk
ALLOWED_HOSTS=
APP_PROTOCOL=https
SOLID_QUEUE_IN_PUMA=true
```

The container serves plain HTTP on port 3000; put a reverse proxy in front for TLS. The Docker build stage uses `SECRET_KEY_BASE_DUMMY=1` while running `assets:precompile`, so no real secret is needed to build the image.

## Testing & CI

```bash
CI=true                        # eager_load in test
PARALLEL_WORKERS=1             # serial test run; default is number_of_processors
PERFORMANCE_TESTS=1            # run opt-in timing tests (use with PARALLEL_WORKERS=1)
COVERAGE=0                     # disable SimpleCov; unset or 1 enables it
```

`RAILS_ENV=test` is set by the test runner. See [Testing Documentation](tests.md) for test commands and coverage notes.

## Environment Files

- **`.env.example`** — committed, commented list of every deployment and production setting. Copy it to `.env.local` and fill in the values.
- **`.env.local`** — ignored by git, one personal central config for production and deployment: Kamal reads it (`config/deploy.yml`, `.kamal/secrets`), and Docker Compose takes it with `--env-file .env.local`.
- **`.env.development.erb`** — ERB template kept in git.
- **`.env.development`** — rendered file, ignored by git. Render it with `bin/process-env` (also called by `bin/setup-development`).
- `.env.development.erb` includes optional development placeholders; the variables actually consumed are the ones listed above.
- Never commit secrets, credentials or local environment files.

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 08:42 AM UTC*
