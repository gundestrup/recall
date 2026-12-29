<!-- Generated from docs/templates/README.gems.md.erb. Edit the template, then run `make update-readmes`. -->

# Key Gems Used

This document outlines the key Ruby gems used in the recall application. For the complete dependency set, use `Gemfile` and `Gemfile.lock`. The versions are read from `Gemfile.lock` at each release, or when you
run `make update-readmes`.

## 📚 Core Rails Stack

### Rails Framework

- **[Rails](https://github.com/rails/rails)** 8.1.4.1 — full-stack web framework
- **[Propshaft](https://github.com/rails/propshaft)** 1.3.2 — asset pipeline
- **[Puma](https://github.com/puma/puma)** 8.2.1 — web server
- **[Bootsnap](https://github.com/Shopify/bootsnap)** 1.27.1 — boot-time caching

### Database & Search

- **[SQLite3](https://github.com/sparklemotion/sqlite3-ruby)** 2.12.0 — database adapter (ships its own SQLite)
- **[activerecord-searchable](https://github.com/mattlins/activerecord-searchable)** 0.1.2 — FTS5 full-text search
- **[CSV](https://github.com/ruby/csv)** 3.4.0 — CSV import/export (Ruby 3.4+)
- **[FriendlyId](https://github.com/norman/friendly_id)** 5.7.0 — human-readable slugs

## 🔐 Authentication & Authorization

- **[Devise](https://github.com/heartcombo/devise)** 5.0.4 — authentication
- **[Devise I18n](https://github.com/tigrish/devise-i18n)** 1.16.1 — authentication translations
- **[Rails I18n](https://github.com/svenfuchs/rails-i18n)** 8.1.2 — framework translations
- **[devise-two-factor](https://github.com/devise-two-factor/devise-two-factor)** 6.4.1 — optional two-step sign-in
- **[rqrcode](https://github.com/whomwah/rqrcode)** 3.2.0 — the QR code that sets it up
- **[rails_error_dashboard](https://github.com/AnjanJ/rails_error_dashboard)** 0.18.1 — records errors for admins
- **[CanCanCan](https://github.com/CanCanCommunity/cancancan)** 3.7.1 — authorization
- **[Responders](https://github.com/heartcombo/responders)** 3.2.1 — dependency of Devise

## 🎨 Frontend & Assets

- **[Importmap Rails](https://github.com/rails/importmap-rails)** 2.2.3 — JavaScript module system
- **[Turbo Rails](https://github.com/hotwired/turbo-rails)** 2.0.23 — navigation and page updates
- **[Stimulus Rails](https://github.com/hotwired/stimulus-rails)** 1.3.4 — JavaScript framework
- **[Bulma Rails](https://github.com/joshuajansen/bulma-rails)** 1.0.4.1 — Bulma CSS framework
- **[Dart Sass Rails](https://github.com/rails/dartsass-rails)** 0.5.1 — Sass compilation
- **[Lucide Rails](https://github.com/heyvito/lucide-rails)** 0.7.4 — icon system
- **[Action Text Trix](https://github.com/rails/actiontext)** 2.1.21 — rich text editor (via Rails Action Text)

## 📦 Background Jobs & Caching

- **[Solid Queue](https://github.com/rails/solid_queue)** 1.7.2 — background job processing
- **[Solid Cache](https://github.com/rails/solid_cache)** 1.0.10 — database-backed caching
- **[Solid Cable](https://github.com/rails/solid_cable)** 4.1.0 — Action Cable adapter

## 📊 Data & Utilities

- **[Pagy](https://github.com/ddnexus/pagy)** 43.9.0 — pagination
- **[Counter Culture](https://github.com/magnusvk/counter_culture)** 3.14.0 — counter caches
- **[Positioning](https://github.com/brendon/positioning)** 0.5.1 — list ordering
- **[fsrs_ruby](https://github.com/ondrejrohon/fsrs_ruby)** 1.0.0 — spaced repetition scheduling (FSRS-6), pinned
- **[Image Processing](https://github.com/janko/image_processing)** 2.3.4 — Active Storage image variants
- **[ruby-vips](https://github.com/libvips/ruby-vips)** 2.3.0 — libvips binding
- **[Dotenv Rails](https://github.com/bkeepers/dotenv)** 3.2.0 — `.env` loading in development and test

## 🧪 Development & Quality Tools

### Code Quality & Security

- **[Brakeman](https://github.com/presidentbeef/brakeman)** 8.1.1 — security scanner
- **[Bundler Audit](https://github.com/rubysec/bundler-audit)** 0.9.3 — gem vulnerability audit
- **[Reek](https://github.com/troessner/reek)** 6.6.0 — code smell detection (advisory in CI)
- **[RuboCop Rails Omakase](https://github.com/rails/rubocop-rails-omakase)** 1.1.0 — Rails style
- **[RuboCop Performance](https://github.com/rubocop/rubocop-performance)** 1.27.0 — performance cops (via Omakase)
- **[i18n-tasks](https://github.com/glebm/i18n-tasks)** 1.3.0 — translation management
- **[AnnotateRb](https://github.com/drwl/annotaterb)** 4.26.0 — model and route annotations
- **[Kamal](https://kamal-deploy.org)** 2.13.0 — deployment

### Development Helpers

- **[Debug](https://github.com/ruby/debug)** 1.13.3 — debugging
- **[Web Console](https://github.com/rails/web-console)** 4.3.0 — browser console

## 🧪 Testing

- **[Minitest](https://github.com/minitest/minitest)** 6.1.0 — test framework (via Rails)
- **[Capybara](https://github.com/teamcapybara/capybara)** 3.40.0 — system testing
- **[Selenium WebDriver](https://github.com/SeleniumHQ/selenium)** 4.55.0 — browser automation
- **[SimpleCov](https://github.com/simplecov-ruby/simplecov)** 1.4.0 — code coverage
- **[SimpleCov Cobertura](https://github.com/simplecov-ruby/simplecov-cobertura)** 4.0.0 — coverage report format for Codecov

## 📋 Gem Management

### Version Strategy

- **Rails**: pinned minor version in `Gemfile` and locked in `Gemfile.lock`
- **SQLite**: pinned by `Gemfile.lock`; no external database server
- **Frontend**: Importmap pins and `dartsass-rails`; no Node.js toolchain
- **Development/test tools**: loaded only in the appropriate Bundler groups

### Security

- **Regular Updates**: keep gems updated for security
- **Vulnerability Scanning**: `bundle exec bundler-audit --update`
- **Importmap Audit**: `bin/importmap audit`
- **Security Patches**: apply promptly when needed

---

[Documentation Index](README.md) · *Last updated: December 28, 2026 at 11:18 PM UTC*
