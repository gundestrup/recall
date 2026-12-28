---
title: "Recall: monitoring gems removed, rate_limit, dynamic sitemap, parallel tests"
tags: [recall, rails, decisions, security, testing, sitemap]
---

# Recall decisions, December 2026

Decisions taken while reviewing the Rails 8.1 / Ruby 3.4.13 `rails7-rebuild` branch of Recall (irecall.dk).

## Removed gems

Blazer, PgHero, Notable and Logstasher were removed. They duplicated each other, needed extra read-only database
users, and the Blazer queries were PostgreSQL specific. The admin dashboard shows the database size and
connection count directly. Their tables (`blazer_*`, `notable_*`, `pghero_*`, `log_entries`) are left in place; a
drop migration is an optional follow-up. `authtrail` is kept because it feeds the suspicious-login mail. (Removed on 28 December 2026 with its table: no page showed
the record.)
Rack::Attack was replaced with Rails `rate_limit` (see below). The QA gems `fasterer`, `rails_best_practices`,
`flay`, `flog` and `bullet` were removed earlier; `rubocop-rails-omakase` already pulls in `rubocop-performance`.

## Rate limiting

`RateLimited` concern (`app/controllers/concerns/rate_limited.rb`): sign-in 5 per 20 seconds per IP and per
email, password reset 3 per hour per IP, sign-up 5 per hour per IP, 300 requests per 5 minutes per IP overall.
Counts live in the shared Rails cache (Solid Cache), so they hold across Puma workers. Switched off in the test
environment (`config.x.rate_limiting`) and switched on by `test/integration/rate_limiting_test.rb`.

## Sitemap

`/sitemap.xml` is a dynamic, cached (1 hour) Builder view of what a guest ability may read, capped at 50,000
URLs. URLs use `RobotsConfig.site_url`, never the Host header. No sitemap_generator, no cron, no files in
`public/`. `robots.txt` is dynamic and points to it. A static `public/robots.txt` would shadow the dynamic one.

## SQLite instead of PostgreSQL (decided 2026-12-15)

> PostgreSQL was only tried during the rebuild. It was never put into use, so there is no PostgreSQL data to move.

The earlier advice was not to migrate just for test speed; the user decided to move anyway, with FTS5 through the
`activerecord-searchable` gem. What changed:

- Integer primary keys replace UUIDs: the gem joins its FTS5 table on `rowid`. URLs already use friendly_id slugs.
- `db/schema.rb` plus one baseline migration replace `db/structure.sql` and the 42 PostgreSQL migrations. The old
  migrations and the PostgreSQL Docker, PgBouncer and role scripts have been deleted. (On 28 December 2026 the baseline and the four migrations after it
  became one, `create_schema`.)
- pg_search became FTS5 indexes (`card_search_index` and so on): every word must match, each as a word prefix,
  `unicode61` tokenizer (case-insensitive for æøå), BM25 ranking. The phonetic (dmetaphone) ranking was dropped.
- `unicode_lower` is registered on every connection for case-insensitive uniqueness and LIKE comparisons.
- Production uses four SQLite files (primary, cache, queue, cable) in `storage/`, which must be a volume. Back up with
  `sqlite3 ... ".backup"`, never by copying a live file.
- `db/seeds/current` is private data from the old site and is not in git; `db/seeds/sample` is the public sample.
- `CurrentSeeder` converts the UUID ids in `db/seeds/current` to integers (legacy `numeric_id` kept) and rebuilds the
  search indexes. (Replaced on 28 December 2026: the data now comes
  [straight from the old database](../database.md#the-data-from-the-old-site).) Rows written with raw SQL, fixtures included, skip the index callbacks, so the test helper rebuilds
  the indexes after fixtures load.
- Result: the full suite (983 tests) runs in about 97 seconds in parallel, against about 20 minutes before.
- Kept: Turbo broadcasts for now. Open question: a public pile page may receive other piles' cards.

## Security findings fixed

- PgHero/Blazer mounted without authentication, now removed.
- Guests could read unpublished cards through JSON/XML; responses now go through `accessible_by`.
- Health endpoint compared a blank key; now needs a configured key and `secure_compare`.
- Solid Queue did not run in production; Puma plugin enabled by default there.
- Dead files crashed production eager load (`lib/gen_url_list.rb`, `lib/pdf_pile.rb`, `user_observer.rb`).
- A private TLS key, `.DS_Store` files and a real bcrypt hash were tracked in a public repo. They are untracked,
  git-ignored, kept out of Docker images (`.dockerignore`), and seeds are redacted. Set `SEED_ADMIN_PASSWORD` to
  seed an admin login. History still holds the old key and hash, so rotate both before publishing.

## Test speed

Minitest with fixtures. On PostgreSQL a full run took about 20 minutes: one `CurrentSeeder.run` (about 4,500 single-row inserts)
took 90 to 125 s on a machine at load average 300+, and it runs about 20 times in the integration tests. Fixes:
batched 500-row inserts (12 to 17 s on the same loaded machine) and `parallelize` (set `PARALLEL_WORKERS=1` to
run in order). Orphaned `osemgrep lsp` processes had been using about 500% CPU.
