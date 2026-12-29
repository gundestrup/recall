---
name: recall-testing
description: Use when adding, running, or debugging tests in the Recall Rails app — Minitest workflow, parallel SQLite workers, seed-based integration tests, SimpleCov accumulation, and verification commands.
---

# Recall Testing

Recall uses Rails/Minitest with SQLite. `AGENTS.md` and `docs/tests.md` are canonical — read them before changing tests. This skill is a short workflow for the project-specific parts that are easy to miss.

## Workflow

1. Read `AGENTS.md` (required first steps, testing expectations, coding guidelines) and `docs/tests.md` (commands, isolation rules, coverage notes).
2. Reproduce a bug or write the new behavior as a focused test first: `bundle exec rails test test/path/to_test.rb`.
3. Run the smallest relevant test, then the full suite and checks before finishing:

   ```bash
   bundle exec rails test
   ./bin/check-tests
   ./bin/check-quality
   ./bin/check-security
   ./bin/check-all
   ```

4. Do not start background workers for tests unless the test explicitly requires them.

## Recall-specific gotchas

- **Parallel workers and SQLite**: `test/test_helper.rb` calls `parallelize`
  by default, with one database per worker (`recall_test.sqlite3_0`,
  `recall_test.sqlite3_1`, ...). Set `PARALLEL_WORKERS=1` for a serial run.
  Tests that seed or truncate shared data must use the existing isolation
  pattern (`use_transactional_tests = true` plus seeds loaded in `setup`, as
  in `test/integration/real_world_integration_test.rb`) so they do not
  interfere with other tests.
- **Fixtures bypass callbacks**: fixtures are inserted with SQL, so the FTS5 search indexes are rebuilt when fixtures load (see `test/test_helper.rb`). Rows written with raw SQL in tests need the same reindex care.
- **Performance tests are opt-in**: they skip unless `PERFORMANCE_TESTS=1`. Run them serially:
  `PERFORMANCE_TESTS=1 PARALLEL_WORKERS=1 bin/rails test test/integration/*performance_test.rb`.
- **Coverage accumulates**: SimpleCov uses a per-PID `command_name` and `merge_timeout 86_400`, so sequential single-file runs merge for 24 hours. Coverage can lag behind deletions/refactors; run `bundle exec simplecov clean` for a fresh baseline. Do not add `simplecov clean` to CI or the Makefile.
- **Rate limiting is off in test**: `config/environments/test.rb` sets `config.x.rate_limiting = false`; `test/integration/rate_limiting_test.rb` switches it on and clears the store.
- **Authorization coverage**: keep CanCanCan ability checks intact (`app/models/ability.rb`) and cover guest, signed-in, and admin behavior in integration tests; see `test/integration/authorization_integration_test.rb` and `test/integration/security_test.rb`.
- **Queries per row**: `test/integration/query_count_test.rb` checks that lists and exports run no extra queries per row. Add new lists there.
- **Chrome's leaked-password warning** is switched off in `test/application_system_test_case.rb`. It swallowed clicks and typing about a second after a sign-in with the test password.
- **Action Text**: cards use `has_rich_text :front` and `has_rich_text :back`; do not assume `front_id`/`back_id` columns.

## Guardrails

- Never weaken authentication, authorization, rate limiting, CSP, or audit logging to make tests pass.
- Follow `AGENTS.md` security and safety rules; do not commit or push unless asked.
- Update `docs/tests.md` when the test workflow changes.
