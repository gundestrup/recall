<!-- Generated from docs/templates/README.development.md.erb. Edit the template, then run `make update-readmes`. -->

# 🚀 Recall Development Guide

This document covers local development setup, the test workflow, and the deployment shape for the Recall application.

## 📋 Table of Contents

- [🚀 Quick Start](#-quick-start)
- [🛠️ Development Environment](#️-development-environment)
  - [Ruby & Rails](#ruby--rails)
  - [SQLite](#sqlite)
  - [Frontend Assets](#frontend-assets)
  - [Web Server Architecture](#web-server-architecture)
  - [Internationalization (i18n)](#internationalization-i18n)
- [🐳 Docker](#-docker)
- [🧪 Testing](#-testing)
- [📊 Performance](#-performance)
- [🔧 Code Quality](#-code-quality)
- [🚀 Deployment](#-deployment)
- [📚 Additional Resources](#-additional-resources)

## 🚀 Quick Start

### Prerequisites

- **Ruby**: 3.4.13 (see `.ruby-version`)
- **Rails**: 8.1.4.1 (locked by Bundler)
- **SQLite**: 3.35 or newer (bundled with the `sqlite3` gem)
- **libvips**: resizes images in cards (`brew install vips`, or `apt-get install libvips`)
- **Git**: latest version

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd recall

# Install Ruby dependencies
bundle install

# Optional: render .env.development from the .env.development.erb template
bin/process-env

# Create the database (storage/recall_development.sqlite3) and load the seed data
bin/rails db:create db:migrate db:seed

# Start the development server (Puma) and the Sass watcher
./bin/dev
```

`./bin/dev` uses `foreman` (installing it if missing) and runs the processes in `Procfile.dev`: `./bin/rails server` (Puma) and `bin/rails dartsass:watch`.

A new clone gets a small made-up sample. The real data is private and comes [from the old site](docs/database.md#the-data-from-the-old-site). The sample has no passwords. To sign in as its admin, set one while seeding the empty database:

```bash
SEED_ADMIN_PASSWORD='choose-a-password' bin/rails db:seed
```

## 🛠️ Development Environment

### Ruby & Rails

```bash
# Install Ruby (using rbenv recommended)
rbenv install 3.4.13
rbenv local 3.4.13

# Install the locked dependencies and verify versions
bundle install
ruby --version
bin/rails --version
```

### SQLite

Nothing to install: the `sqlite3` gem ships its own SQLite. The databases are files in `storage/`:

- Development: `storage/recall_development.sqlite3`, `storage/recall_development_queue.sqlite3` and `storage/recall_development_errors.sqlite3`
- Test: `storage/recall_test.sqlite3` (one copy per parallel worker)
- Production: four files in `storage/` — application, Solid Cache, Solid Queue and Solid Cable

See [Database](docs/database.md) for schema, FTS5 search and seeds.

### Frontend Assets

No Node.js or Yarn install is required. Importmap serves the pinned Turbo, Stimulus and Action Text modules, and `dartsass-rails` compiles Bulma Sass.

```bash
# Watch and compile Sass during development (also run by ./bin/dev)
bin/rails dartsass:watch

# Compile assets for production
bin/rails assets:precompile
```

### Web Server Architecture

The application runs on **Puma**, the Rails default:

```
Internet → Caddy (TLS, compression) → kamal-proxy → Puma (Rails)
```

- `./bin/dev` runs `./bin/rails server` (Puma) for development, on port 3000.
- The production Docker image runs `./bin/rails server`; its entrypoint runs `bin/rails db:prepare`.
- With Kamal, the server's Caddy handles TLS and compression, and Puma listens on port 3000 behind kamal-proxy.
- Rails serves the compiled CSS and JavaScript itself (`config.public_file_server.enabled = true`).
- In production `config/puma.rb` enables the Solid Queue Puma plugin by default (`SOLID_QUEUE_IN_PUMA=true`). Set `SOLID_QUEUE_IN_PUMA=false` when jobs run in a separate `bin/jobs` process.

Puma reads `PORT` (default 3000) and `RAILS_MAX_THREADS` (default 3); `JOB_CONCURRENCY` sets the number of Solid Queue worker processes (`config/queue.yml`).

### Internationalization (i18n)

The application uses Rails i18n with `rails-i18n`, `devise-i18n` and `i18n-tasks`. The available locales are English (`en`, default) and Danish (`da`); missing Danish keys fall back to English.

#### Translation Structure

```
config/locales/
├── en.yml              # English translations (base locale)
└── da.yml              # Danish translations
config/i18n-tasks.yml   # i18n-tasks configuration
```

#### Translation Management

```bash
# Find missing translations
bundle exec i18n-tasks missing

# Add missing keys automatically
bundle exec i18n-tasks add-missing

# Check for unused translations
bundle exec i18n-tasks unused

# Normalize translation files
bundle exec i18n-tasks normalize

# Check translation consistency
bundle exec i18n-tasks check-consistent-interpolations
```

#### Adding New Translations

```erb
<%= t('.title') %>
```

#### Locale Switching

- `?locale=en` or `?locale=da` sets an explicit choice that sticks to generated links.
- A signed-in user's saved locale preference applies on every request.
- Otherwise `Accept-Language` is used, falling back to `en`.
- `LocaleSwitching` handles the precedence; see `app/controllers/concerns/locale_switching.rb`.

#### Best Practices

1. **Never hardcode text** — use translation keys.
2. **Use interpolation** for dynamic content: `%{variable_name}`.
3. **Group translations logically** by feature/controller.
4. **Run `i18n-tasks` regularly** to maintain translation hygiene.
5. **Test with both locales** to ensure proper functionality.

## 🐳 Docker

The repository's Dockerfile builds a **production** image. `docker-compose.yml` runs one `app` container with the SQLite files in `./storage` mounted as a volume (plus `./log` and `./backups`).

```bash
# Build and start the production-like container
docker compose up -d

# View logs
docker compose logs -f app

# Run Rails commands in the container
docker compose exec app bin/rails console
docker compose exec app bin/rails db:migrate

# Stop the container
docker compose down
```

`docker-compose.yml` runs Puma directly on port 3000 and passes `RAILS_ENV=production`, `APP_HOST`, `ALLOWED_HOSTS`, `SECRET_KEY_BASE` and SMTP settings into the container. See [Environment Variables Configuration](docs/configuration.md) for the full list.

For day-to-day development, use the native setup above.

## 🧪 Testing

The application uses Rails/Minitest with SQLite, YAML fixtures and SimpleCov.

- **Database**: one SQLite file per parallel worker (`storage/recall_test.sqlite3_0`, `storage/recall_test.sqlite3_1`, ...)
- **Parallelism**: `test/test_helper.rb` parallelizes by default; set `PARALLEL_WORKERS=1` for a serial run
- **Isolation**: real-world seed tests use `use_transactional_tests = true` and load seeds in `setup`
- **Browser tests**: system tests run separately with `bin/rails test:system`
- **Timing tests**: opt-in with `PERFORMANCE_TESTS=1`

```bash
# Run all tests except browser system tests
bundle exec rails test

# Run serially
PARALLEL_WORKERS=1 bundle exec rails test

# Run browser system tests
bin/rails test:system

# Run a focused test file
bundle exec rails test test/unit/card_test.rb

# Run with coverage
COVERAGE=1 bundle exec rails test

# Opt-in performance tests
PERFORMANCE_TESTS=1 PARALLEL_WORKERS=1 bundle exec rails test test/integration/*performance_test.rb
```

See [Testing Documentation](docs/tests.md) for the latest verified results, isolation rules and SimpleCov accumulation details.

### Quality Assurance

```bash
# Run all quality checks
./bin/check-all

# Individual checks
./bin/check-quality
./bin/check-security
./bin/check-tests
./bin/check-annotations
./bin/check-deprecations
```

## 📊 Performance

- **SQLite** with separate files for Solid Cache, Queue and Cable so their writes never wait for application writes.
- **Solid Cache** (its own SQLite file in production) backs the caching layers (see [Caching](docs/caching.md)): guest-only HTTP caching on public pages (`s-maxage=60`), keyed fragment caching of the list rows (counters, parent slugs, `card.position`, locale and permission flags are part of the keys), and low-level caches for statistics (5 min), sitemap (1 h) and feeds (5 min). Rate-limit counters share the same store. Caching is off by default in development unless `tmp/caching-dev.txt` exists (`bin/rails dev:cache`).
- **YJIT**: enabled with `RUBY_YJIT_ENABLE=1` (set in `Procfile.dev` and `config/deploy.yml`); the admin page shows the live runtime stats.
- **Puma**: the Rails web server; TLS, HTTP/2 and compression are handled by the proxy in front.
- **Database indexes**: keep queries indexed; check `db/schema.rb` and the FTS5 search indexes.

## 🔧 Code Quality

```bash
# Run RuboCop
bundle exec rubocop

# Run Reek (advisory; CI allows failures)
bundle exec reek

# Run Brakeman
bundle exec brakeman

# Check gem vulnerabilities
bundle exec bundler-audit --update
```

See [Code Quality & Security](docs/quality.md) for standards and tool configuration.

## 🚀 Deployment

- **CI/CD**: `.github/workflows/ci.yml` runs the test suite, browser system
  tests (`PARALLEL_WORKERS=1`), security checks (bundler-audit, Brakeman,
  importmap audit), and RuboCop/Reek on pushes and pull requests to `master` and
  `develop`. Deployment is handled by Kamal, not GitHub Actions.
- **Container**: `Dockerfile` builds a production image; the entrypoint runs `bin/rails db:prepare`; Puma serves the app on port 3000.
- **Storage**: mount `storage/` as a persistent volume; the SQLite files must survive deploys.
- **Backups**: use SQLite's `.backup` command (see [Database Backup Guide](docs/backup.md)).
- **Health**: `/up` is the Rails health check; `/health` returns detailed status and requires `X-API-Key` in production (`HEALTH_CHECK_API_KEY`).

### Deploying with Kamal

`config/deploy.yml` deploys to one server that runs `kamal-proxy` and Caddy (`RubyOnRailsDocker/KAMAL_VM.md` in the `homelab` repo). There Puma runs directly behind kamal-proxy and Caddy. Kamal builds the **last commit**, not uncommitted work.

Create `.env.local` first (ignored by git) by copying `.env.example`, which lists and comments every key. Without `SERVER` nothing deploys. Put a password with special characters in single quotes:

```text
SERVER=                 # address of the server
APP_HOST=irecall.dk     # public hostname
ALLOWED_HOSTS=          # extra hostnames, comma-separated
SECRET_KEY_BASE=
DEFAULT_FROM_EMAIL=
SMTP_ADDRESS=
SMTP_PORT=587
SMTP_DOMAIN=
SMTP_USERNAME=
SMTP_PASSWORD=
HEALTH_CHECK_API_KEY=
```

`SECRET_KEY_BASE` must be set, and Docker must be running. Then:

```bash
bin/kamal setup                 # the first time
bin/kamal deploy                # after that
bin/kamal app containers        # versions you can go back to
bin/kamal rollback <version>
```

- `.kamal/hooks/pre-deploy` first backs up the database to `storage/backups` (the newest 14). If that fails, nothing is deployed.
- A rollback goes back to older code, not older data.
- The old and new version share the database for a few seconds, so a migration must work with both.
- The first time, [put the development database on the server](docs/database.md#the-first-production-database) before `bin/kamal setup`.

## 📚 Additional Resources

### Documentation

- [Documentation Index](docs/README.md) — every document
- [Database](docs/database.md) and [Backup](docs/backup.md)
- [Solid Queue](docs/solid-queue.md) and [Caching](docs/caching.md)
- [Contributing Guide](CONTRIBUTING.md)

### Development Tools

- **Rails Console**: `bin/rails console`
- **Database Console**: `bin/rails dbconsole`
- **Route Inspector**: `bin/rails routes`
- **Background Jobs**: `bin/jobs`
- **Solid Queue check**: `bundle exec rake solid_queue:check`

### Background Jobs

```bash
# Start the Solid Queue supervisor
bin/jobs

# Enqueue a job
bin/rails runner "MyJob.perform_later"   # the class of your job

# Check job status
curl http://localhost:3000/health
```

### Health Monitoring

```bash
# Check application health
curl http://localhost:3000/up

# Detailed health check (requires X-API-Key in production)
curl -H "X-API-Key: $HEALTH_CHECK_API_KEY" http://localhost:3000/health

# Run comprehensive checks
./bin/check-all
```

### Community

- **Ruby on Rails Guides**: https://guides.rubyonrails.org
- **Rails API Docs**: https://api.rubyonrails.org
- **Stack Overflow**: tag with `ruby-on-rails`

---

[Documentation Index](docs/README.md) · *Last updated: December 30, 2026 at 08:49 AM UTC*
