<!-- Generated from docs/templates/README.tests.md.erb. Edit the template, then run `make update-readmes`. -->

# Testing

This document describes the Rails/Minitest workflow for recall.

## 📊 Latest Test Run

- **Run date**: December 29, 2026 at 04:52 PM UTC
- **Ruby Version**: 3.4.13
- **Rails Version**: 8.1.4.1
- **Database**: SQLite 3 (FTS5)
- **Result**: `bundle exec rails test` (parallel by default) — 1166 runs, 7453 assertions, 0 failures, 0 errors, 20 skips.


## Running the suite

`bundle exec rails test` runs the Rails/Minitest suite (excluding browser system tests) in parallel by default, with one SQLite database per worker (`storage/recall_test.sqlite3_0`, `storage/recall_test.sqlite3_1`, ...). Set `PARALLEL_WORKERS=1` for a serial run.

```bash
# Full suite (parallel by default)
bundle exec rails test

# Serial run
PARALLEL_WORKERS=1 bundle exec rails test

# Browser system tests (separate from `rails test`)
bin/rails test:system

# Focused test
bundle exec rails test test/services/search_service_test.rb

# With coverage
COVERAGE=1 bundle exec rails test

# Opt-in timing tests (serial)
PERFORMANCE_TESTS=1 PARALLEL_WORKERS=1 bundle exec rails test test/integration/*performance_test.rb
```

The latest full-suite run above ran in parallel, with one SQLite database per worker.

### Browser system tests

Browser system tests are not part of `rails test`. Run them with `bin/rails test:system`; CI runs them with `PARALLEL_WORKERS=1`.

```bash
PARALLEL_WORKERS=1 bin/rails test:system
```

The latest verified run on December 29, 2026, without the screenshot generator: 238 runs, 854 assertions, 0 failures, 0 errors, 0 skips.

## Where tests live

| Folder | Holds |
|--------|-------|
| `test/unit/`, `test/models/` | Models, abilities and model concerns (`test/unit/concerns/`) |
| `test/services/` | Service objects: import/export, search and learning queues |
| `test/controllers/`, `test/functional/` | Controllers |
| `test/integration/` | Cross-component, security, caching and seed-data tests |
| `test/system/` | Browser tests |
| `test/helpers/`, `test/jobs/`, `test/mailers/`, `test/channels/`, `test/lib/` | The matching part of the application |
| `test/support/` | Shared test helpers |

## Test isolation

- The real-world integration tests load the sample (`db/seeds/sample`) in `setup`. The real-world timing tests need the real data: name [a copy of the old database](database.md#the-data-from-the-old-site) with `FILE=`, or they skip. Both replace the application's tables and set `use_transactional_tests = true`, so the changes roll back after each test. Follow the pattern in `test/integration/real_world_integration_test.rb`.
- Each parallel worker gets its own SQLite database, so parallel runs do not share data.
- Fixtures are inserted with SQL, bypassing search-index callbacks; `test/test_helper.rb` rebuilds the FTS5 indexes when fixtures load.
- Timing tests skip unless `PERFORMANCE_TESTS=1`; run them with `PARALLEL_WORKERS=1`.
- Rate limiting is disabled in test (`config.x.rate_limiting = false`); `test/integration/rate_limiting_test.rb` enables it with a memory store.

## Coverage notes

`test/test_helper.rb` starts SimpleCov (`"rails"` profile, branch coverage enabled) unless `COVERAGE=0`. `command_name` includes `Process.pid`, and `merge_timeout` is 86,400 seconds, so sequential single-file runs accumulate coverage for 24 hours instead of overwriting each other. Coverage can therefore lag behind deletions or refactors; run `bundle exec simplecov clean` for a fresh baseline. Do not add automatic `simplecov clean` steps to CI or the Makefile.

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 05:03 PM UTC*
