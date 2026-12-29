---
name: recall-deploy
description: Use when deploying, configuring or troubleshooting production for the Recall Rails app — Kamal, Docker, Puma, environment variables, production SQLite files, backup and restore, rollback, health checks, and moving seed data to the server.
---

# Recall Deployment

Canonical documents: the Deployment section of `README.development.md`, `docs/configuration.md`, `docs/backup.md` and `docs/database.md`.

**Never deploy, roll back, restore, seed or run a command on the server unless the user has asked for exactly that.** Reading files and building locally is fine.

## Before a deploy

1. Run `./bin/check-all`.
2. Check `git status`. Kamal builds the **last commit**, so uncommitted work is not included.
3. Check new migrations: the old and the new version use the same database for a few seconds, and a rollback does not undo a migration.
4. `.env.local` must exist with `SECRET_KEY_BASE`, and Docker must be
   running. Do not print its contents.
5. `bin/kamal config` shows what would be used. Its output can hold private server details, so do not paste it elsewhere.

## How production fits together

- **One server, one container.** SQLite cannot be shared between machines. Never add a second host to `config/deploy.yml`.
- `storage/` holds the four databases, the uploads and the pre-deploy backups. It must stay a persistent volume.
- Solid Queue runs inside Puma.
- The app runs on Puma directly. With Kamal, the server's Caddy handles TLS
  and compression in front of kamal-proxy. `docker-compose.yml` runs Puma on
  port 3000 without a TLS proxy; put one in front for TLS.
- The container's entrypoint runs `db:prepare`, but only when the command ends with `./bin/rails server`. Keep this in mind when changing `cmd`.
- `/up` decides whether Kamal switches to the new version. `/health` needs `X-API-Key`.

## Adding an environment variable

Add it everywhere it is needed: `config/deploy.yml` (`clear` or `secret`),
`.kamal/secrets` for a secret, `docker-compose.yml`, `.env.example`, the
`.env.*.erb` templates and `docs/templates/README.configuration.md.erb`.
Never commit a real value.

## Changing the Ruby version

Keep these the same: `.ruby-version`, the default `RUBY_VERSION` in `Dockerfile`, `AGENTS.md` and `TargetRubyVersion` in `.rubocop.yml`.

## Backup and restore

- Never copy a live SQLite file. Use `sqlite3 <file> ".backup '<target>'"`.
- `.kamal/hooks/pre-deploy` runs `bin/backup-database` first and stops the deploy if it fails. Do not skip the hook.
- Restore with the steps in `docs/backup.md`. They stop the app and keep the current database aside.
- These backups are on the same server. A copy elsewhere is still needed.

## Gotchas

- Sign-up needs working SMTP settings, because accounts are confirmed by email.
- The development database becomes the production database once, before the first deploy: `db:dump_for_production` and the steps in `docs/database.md`. Never copy `storage/recall_development.sqlite3` itself, because it has development passwords and sign-ins. After the first deploy, nothing may replace the live data.
- The real data comes from the old site: DBeaver copies its MySQL database to an SQLite file, and `db:import_old_site` reads it (`IMPORT_FILE` in `.env.local`) (`docs/database.md`). The import adds and updates, and never removes. It refuses to run in production. Try `DRY_RUN=1` first.
- `db:seed` only fills an empty development database with the made-up sample. `db:reset` deletes the database, so do not run it unless the user asks.
- Copies of the old database are private. They must not reach git or a Docker image.
- The `docker` job in `.github/workflows/ci.yml` builds the image and starts it. Keep its environment in step when
  production starts to require a new variable.
- To share or test with real content, use `db:dump_anonymized` (`docs/database.md`), never a backup. Card texts are not checked.
- GitHub Actions runs tests, browser tests, security checks and lint on
  `master` and `develop`.
  Deployment is separate and always goes through Kamal.

## Tests

`test/integration/{production_readiness,production_mail,production_static_files}_test.rb`, `test/unit/solid_databases_configuration_test.rb`, `test/controllers/health_controller_test.rb`.
