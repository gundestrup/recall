<!-- Generated from docs/templates/README.backup.md.erb. Edit the template, then run `make update-readmes`. -->

# Database Backup Strategy

## Overview

recall keeps its data in SQLite files in `storage/`:

| File | Holds |
|------|-------|
| `recall_production.sqlite3` | The application data (users, categories, piles, cards) and the full-text search indexes |
| `recall_production_cache.sqlite3` | Solid Cache entries. Disposable |
| `recall_production_queue.sqlite3` | Solid Queue jobs. Back up if lost jobs matter |
| `recall_production_errors.sqlite3` | Recorded errors, kept 30 days. No backup needed |
| `recall_production_cable.sqlite3` | Solid Cable messages. Disposable |

Only the primary file must be backed up. The search indexes are inside it, and `reindex_all` on `Card`, `Pile`,
`Category` and `CategoryType` rebuilds them if they are ever lost.

## Never copy a live database file

Copying a SQLite file while the application writes can produce a broken copy. Use SQLite's own backup command, which
takes a consistent snapshot while the application keeps running:

```bash
sqlite3 storage/recall_production.sqlite3 ".backup 'backups/recall_$(date +%Y%m%d_%H%M%S).sqlite3'"
```

In Docker:

```bash
docker compose exec app sqlite3 storage/recall_production.sqlite3 ".backup '/backups/recall_$(date +%Y%m%d_%H%M%S).sqlite3'"
```

## Schedule

Kamal runs `bin/backup-database` before every deploy and rollback
(`.kamal/hooks/pre-deploy`), writing `storage/backups/pre-deploy-*.sqlite3`
and keeping the newest 14. A failed backup stops the deploy.

A daily backup with seven days of history is a reasonable extra start (cron):

```bash
0 2 * * * cd /rails && sqlite3 storage/recall_production.sqlite3 ".backup '/backups/recall_$(date +\%Y\%m\%d).sqlite3'" && find /backups -name 'recall_*.sqlite3' -mtime +7 -delete
```

For continuous replication to object storage, use [Litestream](https://litestream.io) next to the application.

## Verify and restore

```bash
# Check a backup
sqlite3 backups/recall_20261215.sqlite3 "PRAGMA integrity_check;"

# Restore: stop the application, replace the file, start it again
cp backups/recall_20261215.sqlite3 storage/recall_production.sqlite3
rm -f storage/recall_production.sqlite3-wal storage/recall_production.sqlite3-shm
```

Test a restore regularly. A backup that has never been restored is not yet a backup.

## Restore with Kamal

Everything entered since the backup is lost from the site, so choose the newest backup that is good. List the backups
and the versions of the app:

```bash
bin/kamal server exec "docker run --rm -v recall_storage:/s busybox ls -l /s/backups"
```

```bash
bin/kamal app containers
```

1. If a new version caused the problem, go back first with `bin/kamal rollback <version>`. Otherwise the new version
   migrates the restored database again when it starts.
2. Stop the app. The site is down until step 4:

   ```bash
   bin/kamal app stop
   ```

3. Put the backup in place (replace `<backup>` with the file name). The current database moves to `before-restore` in
   the volume. If that folder exists or the backup is missing, nothing is changed:

   ```bash
   bin/kamal server exec 'docker run --rm -v recall_storage:/s busybox sh -ec "test -s /s/backups/<backup>; mkdir /s/before-restore; mv /s/recall_production.sqlite3* /s/before-restore/; cp /s/backups/<backup> /s/recall_production.sqlite3; chmod 600 /s/recall_production.sqlite3; chown -R 1000:1000 /s/recall_production.sqlite3 /s/before-restore"'
   ```

4. Start the version that was running. Name it, because Kamal otherwise looks for the version of your last commit:

   ```bash
   bin/kamal app start --version <version>
   ```

5. Check the site. Then delete `before-restore`, or the next restore will refuse:

   ```bash
   bin/kamal server exec "docker run --rm -v recall_storage:/s busybox rm -r /s/before-restore"
   ```

## Moving data between environments

- From the old site to development: [import a file](database.md#the-data-from-the-old-site).
- From development to production, once: [the first production database](database.md#the-first-production-database).
- For tests and demos: [a copy without personal data](database.md#a-copy-without-personal-data).

## Related documentation

- [Database](database.md) — files, schema and seeds
- [Binstubs & Rake Tasks](scripts-and-tasks.md) — binstubs and seed tasks

---

[Documentation Index](README.md) · *Last updated: December 30, 2026 at 08:49 AM UTC*
