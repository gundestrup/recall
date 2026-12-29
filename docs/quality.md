<!-- Generated from docs/templates/README.quality.md.erb. Edit the template, then run `make update-readmes`. -->

# 🏆 Code Quality & Security Guide

This document describes the quality standards, tools and checks used in the Recall application.

## 🎯 Overview

Quality is enforced through RuboCop, Reek (advisory), Brakeman, bundler-audit, importmap audit, Minitest and SimpleCov. The canonical commands are the repository binstubs.

## 🔧 Quality Tools

### Automated Checks

```bash
# Run all checks (quality + security + tests)
./bin/check-all

# Individual checks
./bin/check-quality      # RuboCop (critical), Reek (advisory), annotations, Solid Queue check
./bin/check-security     # Brakeman (advisory), bundler-audit, importmap audit
./bin/check-tests        # test suite
./bin/check-annotations  # AnnotateRb model and route annotations
./bin/check-deprecations # Ruby/Rails deprecation scan
```

### Code Analysis Tools

- **RuboCop** — Ruby style, Rails and performance cops (`rubocop-rails-omakase`)
- **Reek** — code smell detection (advisory; CI allows failures)
- **Brakeman** — Rails security scanner (advisory in `./bin/check-security`, critical in CI)
- **bundler-audit** — gem vulnerability audit (critical)
- **importmap audit** — JavaScript dependency audit (critical)
- **AnnotateRb** — model and route annotations
- **i18n-tasks** — missing and unused translation detection

### Configuration Files

- `.rubocop.yml` — RuboCop configuration (Omakase + performance)
- `.reek.yml` and `.reekignore` — Reek configuration
- `.github/workflows/ci.yml` — CI jobs for tests, security and lint

## 📏 Code Standards

### Ruby & Rails

- Follow existing Rails, Ruby, Minitest, ERB and JavaScript conventions.
- Prefer small, focused changes over broad refactors.
- Keep authorization checks intact; review CanCanCan abilities for new actions and resources.
- Never log passwords, tokens, credentials or other secrets.
- For database changes, add migrations and consider SQLite indexes, integer ids, foreign keys and counters.
- For Action Text, use `has_rich_text` associations; cards have no `front_id`/`back_id` columns.

### Style

- 2-space indentation, no tabs.
- Keep methods small and focused; extract helpers or service objects when logic grows.
- Use semantic naming for methods and variables.
- Preserve existing comments; add comments only where behavior is non-obvious.

## 🧪 Testing Standards

The project uses Rails/Minitest with YAML fixtures and SimpleCov. See [Testing Documentation](tests.md) for commands, isolation rules and current results.

### Coverage

- New behavior should have tests at the appropriate level: model/unit, service, controller, integration or system.
- Aim for high line and branch coverage on changed code; CI uploads coverage to Codecov.
- SimpleCov accumulates sequential single-file runs for 24 hours (`merge_timeout 86_400`). Run `bundle exec simplecov clean` for a fresh baseline; do not add automatic `simplecov clean` steps to CI or the Makefile.

### Testing Best Practices

```ruby
class CardTest < ActiveSupport::TestCase
  test "requires a pile" do
    card = Card.new(front: "Question", back: "Answer")
    assert_not card.valid?
    assert_includes card.errors[:pile], "must exist"
  end
end
```

- Use fixtures for shared test data; create records explicitly for edge cases.
- Use Rails transactional tests for database isolation.
- Keep real-world seed tests isolated: they load the seed data in `setup` with `use_transactional_tests = true`.
- Cover guest, signed-in and admin behavior for authorization changes.
- Do not weaken authentication, authorization, rate limiting, CSP or audit logging to make tests pass.

## ⚡ Performance Optimization

### Database

- SQLite uses indexes, integer primary keys and FTS5 search tables (`*_search_index`).
- Keep queries indexed; use `includes` to avoid N+1 queries.
- Counter caches (`categories.cards_count`, `piles.cards_count`, `users.cards_count`) avoid repeated counting.
- Production keeps Solid Cache, Queue and Cable in separate SQLite files so their writes do not contend with application writes.

### Caching

- Guest-only HTTP caching (`PublicCaching`) marks public pages for shared caches for 60 seconds.
- Fragment caching covers list rows (`cards/_card_row`, `piles/_pile_row`, `categories/_category_row`); counters belong in fragment keys because they change without touching `updated_at`.
- Cached statistics use a 5-minute TTL (`StatisticsConcern::STATISTICS_TTL`).
- See [Caching](caching.md) for the full rules.

### Runtime

- **YJIT**: set `RUBY_YJIT_ENABLE=1` (default in `Procfile.dev` and `config/deploy.yml`); the admin page shows the live runtime stats.
- **Puma**: the Rails web server; Caddy and kamal-proxy handle TLS and compression in front of it.
- **Assets**: Propshaft with digest filenames and long cache headers; Dart Sass compiles Bulma.

## 🔒 Security Practices

### Input & Output

- Use strong parameters in controllers.
- Rely on ActiveRecord parameterized queries; never interpolate user input into SQL.
- Rails auto-escapes views; do not use `.html_safe` on user content. Action Text content is sanitized.
- Validate all user input.

### Authentication & Authorization

- Devise handles authentication; CanCanCan abilities live in `app/models/ability.rb`.
- Rate limiting uses Rails `rate_limit` through `RateLimited`; the limits are listed in the [Security Policy](../SECURITY.md#rate-limiting).

### Transport & Headers

- Production sets `config.assume_ssl = true`; `FORCE_SSL=true` enables `config.force_ssl`.
- Security checks: `./bin/check-security`, `bundle exec brakeman`, `bundle exec bundler-audit --update`, `bin/importmap audit`.

## 🔄 Continuous Integration

`.github/workflows/ci.yml` runs on pushes and pull requests to `master` and
`develop`:

1. **test** — `bin/rails test` and `bin/rails test:system` (with
   `PARALLEL_WORKERS=1`), uploads coverage to Codecov and screenshots on
   failure.
2. **security** — bundler-audit, Brakeman and importmap audit.
3. **lint** — RuboCop; Reek is advisory (`continue-on-error: true`).
4. **docker** — builds the production image, starts it and asks for `/up`, the front page, the sign-up page and `/health`. The
   tests run outside the image, so only this job shows that it starts.

Deployment is handled by Kamal (`bin/kamal deploy`), not GitHub Actions.

## 📊 Quality Metrics

- **Test coverage**: reported by SimpleCov/Codecov; keep new code covered.
- **Security vulnerabilities**: no critical vulnerabilities in gem or importmap audits.
- **Static analysis**: RuboCop clean; Reek and Brakeman warnings reviewed.
- **Performance**: page load targets and SQLite query efficiency are reviewed in pull requests.

## 🔄 Background Jobs Quality

```bash
# Validate Solid Queue configuration
bundle exec rake solid_queue:check

# Start the supervisor (or use SOLID_QUEUE_IN_PUMA=true in production)
bin/jobs

# Check the health endpoint
curl http://localhost:3000/health
```

- Jobs should be idempotent, safe to retry and have reasonable timeouts.
- See [Solid Queue Configuration](solid-queue.md).

## 🏥 Health Monitoring

```bash
# Rails health check
curl http://localhost:3000/up

# Detailed health check (requires X-API-Key in production)
curl -H "X-API-Key: $HEALTH_CHECK_API_KEY" http://localhost:3000/health

# Run comprehensive checks
./bin/check-all
```

Health checks cover database connectivity, cache round-trip, Active Storage configuration, Solid Queue status and uptime. When a check fails, `/health` answers `503` with `"status": "error"`.

## 📚 Related Documentation

- **[Main README](../README.md)** — application overview
- **[Testing Documentation](tests.md)** — test coverage and strategy
- **[Development Guide](../README.development.md)** — development setup
- **[Security Policy](../SECURITY.md)** — reporting and security practices
- **[Statistics Management](statistics.md)** — statistics system documentation

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 08:42 AM UTC*
