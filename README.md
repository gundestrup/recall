<!-- Generated from docs/templates/README.md.erb. Edit the template, then run `make update-readmes`. -->

# Recall

A Rails 8.1.4.1 application for flashcard categories, piles and learning management, with authentication, authorization, search and quality automation.

[![CI](https://github.com/gundestrup/recall/actions/workflows/ci.yml/badge.svg)](https://github.com/gundestrup/recall/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/gundestrup/recall/graph/badge.svg)](https://codecov.io/gh/gundestrup/recall)
[![CodeFactor](https://www.codefactor.io/repository/github/gundestrup/recall/badge)](https://www.codefactor.io/repository/github/gundestrup/recall)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=gundestrup_recall&metric=alert_status)](https://sonarcloud.io/dashboard?id=gundestrup_recall)
[![Ruby 3.4](https://img.shields.io/badge/ruby-3.4-cc342d?logo=ruby&logoColor=white)](https://www.ruby-lang.org/)
[![Rails 8.1](https://img.shields.io/badge/rails-8.1-d30001?logo=rubyonrails&logoColor=white)](https://rubyonrails.org/)
[![SQLite](https://img.shields.io/badge/database-SQLite-003b57?logo=sqlite&logoColor=white)](https://sqlite.org/)
[![Style: rubocop-rails-omakase](https://img.shields.io/badge/style-rubocop--rails--omakase-informational)](https://github.com/rails/rubocop-rails-omakase)
[![License: AGPL-3.0-or-later](https://img.shields.io/badge/license-AGPL--3.0--or--later-blue.svg)](LICENSE)
<!-- markdownlint-disable MD033 -->
[<img src="https://devin.ai/assets/askdeepwiki.png" alt="Ask DeepWiki" height="20"/>](https://deepwiki.com/gundestrup/recall)
<!-- markdownlint-enable MD033 -->

## 📚 Table of Contents

- [🚀 Getting Started](#-getting-started)
  - [Prerequisites](#prerequisites)
  - [Installation](#installation)
- [📊 Features](#-features)
- [💾 Database & Backup](#-database--backup)
- [⚙️ Environment Configuration](#️-environment-configuration)
- [📚 Documentation](#-documentation)
- [🧪 Testing](#-testing)
- [🛡️ Code Quality & Security](#️-code-quality--security)
- [🔄 Background Jobs & Health Monitoring](#-background-jobs--health-monitoring)
- [📄 License](#-license)
- [🔗 Related Links](#-related-links)

## 🚀 Getting Started

### Prerequisites

- **Ruby**: 3.4.13 (see `.ruby-version`)
- **Rails**: 8.1.4.1 (locked by Bundler)
- **libvips**: resizes card images

SQLite ships with the `sqlite3` gem, and no Node.js or Yarn is required. See the [Development Guide](README.development.md) for details.

### Installation

```bash
git clone https://github.com/gundestrup/recall.git
cd recall

bundle install
bin/rails db:create db:migrate db:seed
./bin/dev
```

Open [http://localhost:3000](http://localhost:3000) in your browser.

The sample data contains no passwords. The [Development Guide](README.development.md#installation) shows how to set one for the seeded admin.

## 📊 Features

### Core Functionality

- **Flashcard management**: categories, piles and cards with Action Text rich content
- **Learning mode**: spaced repetition with FSRS-6 for signed-in users (`FsrsScheduler`, `StudyQueue`), with the standard weights or a user's own override; guests browse the cards in order
- **Search & filter**: full-text search through SQLite FTS5 (`activerecord-searchable`)
- **Feeds**: RSS, JSON and XML feeds for published content
- **Import & export**: CSV, JSON and XML with role-based authorization
- **User management**: Devise authentication and CanCanCan authorization
- **Internationalization**: English and Danish (`en`, `da`) with locale switching

### Technical Stack

- **Rails**: 8.1.4.1 with Ruby 3.4.13
- **Database**: SQLite 3 (FTS5) with integer primary keys, friendly_id slugs and counter caches
- **Background jobs, caching & Action Cable**: Solid Queue, Solid Cache and Solid Cable on separate SQLite files in production
- **Frontend**: Hotwire (Turbo + Stimulus), Importmap, Bulma, Dart Sass and lucide-rails icons
- **Caching**: guest-only HTTP caching (`PublicCaching`), keyed fragment caching of list rows and 5-minute cached statistics; see [Caching](docs/caching.md)
- **Rate limiting**: Rails `rate_limit` through the `RateLimited` concern (no Rack::Attack)
- **Web server**: Puma; TLS and compression are handled by Caddy and kamal-proxy. `RUBY_YJIT_ENABLE=1` is set in `Procfile.dev` and `config/deploy.yml`

### Security & Quality

- **Authentication**: Devise with confirmable users
- **Authorization**: CanCanCan abilities in `app/models/ability.rb`
- **Rate limiting**: sign-in, password reset, sign-up and all requests are throttled
- **Host & transport security**: `APP_HOST` host authorization, SSL assumptions and secure headers
- **Static analysis**: RuboCop (Rails Omakase + performance), Reek (advisory) and Brakeman
- **Dependency scanning**: bundler-audit and importmap audit
- **CI/CD**: GitHub Actions runs tests, browser system
  tests, security checks and lint
- **Coverage**: SimpleCov with branch coverage

## 💾 Database & Backup

Recall keeps its data in SQLite files in `storage/`. Production uses four files: the application database plus Solid Cache, Solid Queue and Solid Cable. See [Database](docs/database.md) for the schema, FTS5 search and seeds, and [Database Backup Guide](docs/backup.md) for backup and restore.

Back up the primary file with SQLite's `.backup` command; never copy a live database file. `storage/` must be a volume that survives deploys.

## ⚙️ Environment Configuration

Configuration is environment-based. See [Environment Variables Configuration](docs/configuration.md) for the complete list. Production requires `SECRET_KEY_BASE`, `APP_HOST` and SMTP settings for account-confirmation email. `DATABASE_PATH` changes the primary SQLite path; the cache, queue and cable paths are fixed in `config/database.yml`.

## 📚 Documentation

The [Documentation Index](docs/README.md) lists every document. Start with:

- [Development Guide](README.development.md) — local setup, testing, assets and deployment
- [Contributing Guide](CONTRIBUTING.md) — quality standards and workflow
- [Security Policy](SECURITY.md) — reporting and security practices
- [Testing](docs/tests.md) — test suite, isolation and coverage
- [Environment Configuration](docs/configuration.md) — environment variables
- [Database](docs/database.md) — SQLite, FTS5, schema and seeds

### Quick Reference

#### User Permissions

| Role | Permissions |
|------|-------------|
| **Guest** | Read published categories, piles and cards; learn published piles; export published piles; use feeds |
| **User** | Create piles in public categories; manage own piles and cards there, published or not; read all own content; export own piles; import into own published piles in public categories |
| **Admin** | Full access, category types, user management, import/export and health/background-job access |

#### Key Gems Used

- **[Devise](https://github.com/heartcombo/devise)** — authentication
- **[CanCanCan](https://github.com/CanCanCommunity/cancancan)** — authorization
- **[Solid Queue](https://github.com/rails/solid_queue)** — background jobs
- **[Solid Cache](https://github.com/rails/solid_cache)** — caching
- **[Solid Cable](https://github.com/rails/solid_cable)** — Action Cable
- **[SQLite3](https://github.com/sparklemotion/sqlite3-ruby)** + **[activerecord-searchable](https://github.com/mattlins/activerecord-searchable)** — database and FTS5 search
- **[FriendlyId](https://github.com/norman/friendly_id)** — human-readable URLs
- **[Pagy](https://github.com/ddnexus/pagy)** — pagination
- **[Counter Culture](https://github.com/magnusvk/counter_culture)** — counters
- **[Positioning](https://github.com/brendon/positioning)** — list ordering
- **[fsrs_ruby](https://github.com/ondrejrohon/fsrs_ruby)** — FSRS-6 spaced repetition
- **[Lucide Rails](https://github.com/heyvito/lucide-rails)** — icons
- **[Bulma Rails](https://github.com/joshuajansen/bulma-rails)** + **[dartsass-rails](https://github.com/rails/dartsass-rails)** — styling

#### Stimulus Controllers

- `card-reveal` — reveal/hide card answers with keyboard support
- `dark-mode` — toggle dark/light theme with persistence
- `dropdown` — Bulma navbar and dropdown menus
- `flash` — auto-dismiss flash messages
- `keyboard-navigation` — keyboard navigation for lists and tables
- `publish-toggle` — toggle publish state with immediate feedback
- `rich-text` — load the editor where it is used, and explain refused files
- `tooltip` — show the label of icon-only buttons on hover and keyboard focus

## 🧪 Testing

Run the suite with `bundle exec rails test` (parallel by default; `PARALLEL_WORKERS=1` for a serial run). Browser system tests run separately with `bin/rails test:system`. Timing tests are opt-in:

```bash
PERFORMANCE_TESTS=1 PARALLEL_WORKERS=1 bundle exec rails test test/integration/*performance_test.rb
```

See [Testing Documentation](docs/tests.md) for isolation rules, SimpleCov accumulation and the latest verified results.

## 🛡️ Code Quality & Security

```bash
./bin/check-all          # quality + security + tests
./bin/check-quality      # RuboCop, Reek (advisory), annotations
./bin/check-security     # Brakeman, bundler-audit
./bin/check-tests        # test suite
./bin/check-annotations  # model and route annotations
./bin/check-deprecations # deprecated code detection
```

See [Code Quality & Security](docs/quality.md) and [Security Policy](SECURITY.md).

## 🔄 Background Jobs & Health Monitoring

```bash
bin/jobs                                   # start the Solid Queue supervisor
bundle exec rake solid_queue:check         # validate the Solid Queue configuration
curl http://localhost:3000/health          # detailed health endpoint
curl http://localhost:3000/up              # Rails health check
```

In production `/health` requires an `X-API-Key` header matching `HEALTH_CHECK_API_KEY`; with no key configured it returns `401`. See [Solid Queue Configuration](docs/solid-queue.md) and [Authentication Guide](docs/authentication.md).

## 📄 License

Copyright (C) 2026 Svend Gundestrup.

This project is licensed under the GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`) — see the [LICENSE](LICENSE) file for details.

## 🔗 Related Links

- **[Ruby on Rails](https://rubyonrails.org/)** — web framework
- **[SQLite](https://www.sqlite.org/)** — database
- **[Devise](https://github.com/heartcombo/devise)** — authentication
- **[CanCanCan](https://github.com/CanCanCommunity/cancancan)** — authorization
- **[Stimulus](https://github.com/hotwired/stimulus)** — JavaScript framework
- **[Solid Cache](https://github.com/rails/solid_cache)** — caching system

---

[Documentation Index](docs/README.md) · *Last updated: December 29, 2026 at 05:03 PM UTC*
