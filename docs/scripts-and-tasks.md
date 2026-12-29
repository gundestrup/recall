<!-- Generated from docs/templates/README.scripts_tasks.md.erb. Edit the template, then run `make update-readmes`. -->

# Binstubs & Rake Tasks Documentation

## Overview

Binstubs in `bin/` handle setup and checks; Rake tasks handle application-level operations. Commands use repository binstubs (`bin/rails`) and Bundler.

## 🔧 Rake Tasks

### Project Tasks

| Task | Purpose |
|------|---------|
| `db:import_old_site` | Bring the data over [from the old site](database.md#the-data-from-the-old-site) (`IMPORT_FILE` in `.env.local` names the copy, `DRY_RUN=1` changes nothing) |
| `db:dump_anonymized` | Copy the database to `storage/dumps/` [without personal data](database.md#a-copy-without-personal-data) |
| `db:dump_for_production` | Copy the database to `storage/dumps/` as [the first production database](database.md#the-first-production-database) |
| `db:disable_two_factor` | Turn off two-step sign-in for `EMAIL=address` |
| `db:set_password` | Set the password of `EMAIL=address`, asked for on the terminal |
| `db:auto_annotate` | Annotate models and routes (also runs after `db:migrate` and `db:rollback` in development) |
| `admin:slugs_generate` | Generate slugs for category types, categories, piles and cards that have none |
| `admin:slugs_check` | Report slug coverage |
| `backfill_counter_culture:backfill_all` | Backfill counter caches |
| `version:show`, `version:bump[patch]` | Show the version, or raise it (`patch`, `minor`, `major`) date the changelog and refresh these docs for a [release](../CONTRIBUTING.md#-releases) |
| `screenshots:getting_started` | Regenerate the getting-started screenshots for every locale (needs Chrome and ImageMagick). The Screenshots CI workflow does this on pushes to `master` that change views, styles, JavaScript or locales, and opens a pull request when the images differ |
| `solid_queue:check` | Validate Solid Queue configuration for the current environment |
| `solid_queue:start` | Start the Solid Queue supervisor |

### Standard Rails Tasks

`db:migrate`, `db:seed`, `db:prepare`, `db:reset`, `log:clear`, `tmp:clear`, `assets:precompile`, `dartsass:watch` and the other Rails tasks work as usual.

### Makefile

```bash
make test             # bundle exec rails test
make quality          # ./bin/check-all
make update-stats     # run tests and update docs/data + READMEs from templates
make update-readmes   # regenerate READMEs from existing test data
make clean            # remove *.bak, *.tmp, .DS_Store and cached test output
make status           # show Ruby/Rails versions and test statistics
```

## 🔄 Separation of Concerns

- **Binstubs** handle setup, checks and deployment helpers.
- **Rake tasks** handle application data (import, copies, annotations, slugs, counters).
- **Solid Queue recurring tasks** (`config/recurring.yml`) handle scheduled application jobs in production.

## 🐛 Troubleshooting

```bash
# Check the health endpoint
curl http://localhost:3000/health

# Validate Solid Queue configuration
bundle exec rake solid_queue:check

# Inspect the production SQLite file
sqlite3 storage/recall_production.sqlite3 "PRAGMA integrity_check;"
```

## 📚 Related Documentation

- [Environment Variables Configuration](configuration.md) — environment setup
- [Development Guide](../README.development.md) — development workflow
- [Database](database.md) — SQLite architecture
- [Database Backup Guide](backup.md) — backup and restore
- [Solid Queue Configuration](solid-queue.md) — background jobs
- [Security Policy](../SECURITY.md) — security practices

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 05:03 PM UTC*
