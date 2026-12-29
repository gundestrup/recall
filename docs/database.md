<!-- Generated from docs/templates/README.stack_database.md.erb. Edit the template, then run `make update-readmes`. -->

# Database

recall uses **SQLite** with full-text search on **FTS5**.

## Files

Development and test: `storage/recall_development.sqlite3` and `storage/recall_test.sqlite3` (each parallel test
worker gets its own copy). Production: four files in `storage/`, one each for the application, Solid Cache, Solid
Queue and Solid Cable (see `config/database.yml`). `storage/` must be a volume that survives deploys.

## Why SQLite

- No database server to run, secure or upgrade, and no connection pooler.
- A backup is one consistent file (see [backup](backup.md)).
- Every test worker gets its own database file, so the suite runs in parallel.

The trade-off is one writer at a time. The app is read-heavy, and Solid Queue, Cache and Cable have their own files,
so their writes never wait for the application's.

## Schema

`db/schema.rb` is the source of truth. `db/migrate` holds one migration that creates the whole database,
and the migrations added since.

Primary keys are integers, because the full-text index is joined on SQLite's `rowid`. URLs use friendly_id slugs.

## Full-text search

`activerecord-searchable` keeps one FTS5 table per model (`card_search_index`, `pile_search_index`,
`category_search_index`, `category_type_search_index`) in step with the records through callbacks. The `Searchable`
concern adds `search_by_name`, `search_by_content` and `search_by_rich_text`:

- every word must be present, and each word matches the start of a word (`kardio` finds `kardiologi`);
- the tokenizer is `unicode61`, which ignores case for every letter (æ, ø and å included);
- results are ranked by BM25, with the head of a card weighted above its text.

Rows written without callbacks (fixtures, the sample, the import from the old site) are not indexed. Call `reindex_all`
on the four models afterwards. The test helper, `SampleSeeder` and `OldSiteImport` do this.

## Case-insensitive comparisons

SQLite only ignores case for A-Z. `config/initializers/sqlite_unicode.rb` registers `unicode_lower` on every
connection and uses it for `uniqueness: { case_sensitive: false }`, so æ, ø and å compare correctly.

## Seeds

`bin/rails db:seed` fills an empty development database with a small, made-up sample (`db/seeds/sample/`). It never
replaces data that is there, and production has no seeds. `bin/rails db:reset` deletes the development database and
starts over with the sample.

## The data from the old site

The real data comes from the old site's MySQL database. [DBeaver](https://dbeaver.io) copies it to an SQLite file, and
Recall reads that file. Both steps can be repeated whenever you want newer data.

### 1. Copy the old database to a file

1. In DBeaver, connect to the old database (**Database → New Database Connection → MySQL**). If the server only answers
   from the inside, fill in the **SSH** tab.
2. Make a second connection of the type **SQLite**. As **Path**, choose the new file `storage/original.sqlite` in this
   project. For another place, set `IMPORT_FILE` in `.env.local`, such as `~/Downloads/irecall.sqlite`.
3. Under the old database's **Tables**, select `users`, `categories`, `piles` and `cards`. Recall ignores all others.
4. Right-click them and choose **Export Data**, then **Database** as the target.
5. Choose the SQLite connection as the target container, leave the mapping of the tables on **create**, and proceed.
6. Disconnect the SQLite connection, so that everything is written to the file.

For newer data, use a new file or delete the old one first. Otherwise every row is in it twice, and the import stops.

### 2. Import the file

See what would happen, without changing anything:

```bash
bin/rails db:import_old_site DRY_RUN=1
```

Then import it:

```bash
bin/rails db:import_old_site
```

| | What the import does |
|---|---|
| New users, categories, piles and cards | Added with the id they have on the old site, and published |
| Read counts | Always taken from the file |
| Users and cards that are here already | Replaced only if the old site's version is newer. What you changed here stays |
| Names of categories and piles that are here already | Kept |
| Accounts that were never activated | Left out, unless they own a pile |
| Passwords | Never read. Everyone chooses [a new one](#the-users-from-the-old-site) |
| Headings | Become plain text: `&oslash;` turns into ø, and `<br>` disappears |
| The same name twice in a pile or category | The later one gets its id added, as in "Heart (12)" |

It is all or nothing: an error leaves the database as it was. It refuses to run in production, because the live site has
newer data than the old one. `lib/old_site_import.rb` has the details.

**The file is private.** It holds names, email addresses and the old passwords in a weak form. Git and Docker ignore
`*.sqlite` files. Delete it when the new site is running.

## The first production database

The development database becomes the production database. This happens **once, before the first deploy**. After that,
production holds what the users enter, and no deploy replaces it.

1. Make the copy. If the old site has changed since the last [import](#the-data-from-the-old-site), import a new file
   first:

   ```bash
   bin/rails db:dump_for_production
   ```

   The copy holds no passwords, sessions, two-step sign-in or API keys: make new keys on the live site.

   It writes `storage/dumps/production.sqlite3` with all users, categories, piles, cards and learning history. Passwords,
   tokens, IP addresses and sign-ins are left out, the administrator's development password included.

2. Put it in the volume on the server (`<server>` is `SERVER` in `.env.local`). It refuses if a database is there:

   ```bash
   ssh -i <deploy key> deploy@<server> 'docker run --rm -i -v recall_storage:/s busybox sh -ec "test ! -s /s/recall_production.sqlite3 || { echo A database is already there. Nothing changed. >&2; exit 1; }; cat > /s/recall_production.sqlite3; chmod 600 /s/recall_production.sqlite3; chown -R 1000:1000 /s"' < storage/dumps/production.sqlite3
   ```

3. Only if step 1 said that there are uploaded pictures, copy those too:

   ```bash
   COPYFILE_DISABLE=1 tar -C storage --exclude '*.sqlite*' --exclude dumps --exclude backups -cf - . | ssh -i <deploy key> deploy@<server> 'docker run --rm -i -v recall_storage:/s busybox sh -ec "tar -C /s -xf -; chown -R 1000:1000 /s"'
   ```

4. Deploy. The backup before the deploy checks the file, and stops everything if it was damaged on the way:

   ```bash
   bin/kamal setup
   ```

5. Nobody has a password now. Choose yours with "Forgot your password?" on the site, which also shows that email works.
   If it does not work yet, set it on the server:

   ```bash
   bin/kamal app exec --interactive --reuse "bin/rails db:set_password EMAIL=<your address>"
   ```

6. Compare the numbers on the admin dashboard with the ones from step 1, then delete the copy:

   ```bash
   rm storage/dumps/production.sqlite3
   ```

### The users from the old site

Their accounts are confirmed but have no password, so nobody can sign in to them. The sign-in page tells them to
choose a new password, and the link in the email works for 6 hours. Only the owner of the email address can do this.
If the address no longer works, an administrator can [correct it](authentication.md#user-management).

## A copy without personal data

For tests and demos with realistic data, make an anonymised copy instead of using the real database:

```bash
bin/rails db:dump_anonymized
```

It writes a new file in `storage/dumps/` (`TO=path` chooses another) and prints the password that all users share
(`PASSWORD=` chooses it). The real database is only read, so this is safe while the app runs.

| In the copy | |
|---|---|
| Users | Replaced by Test Admin, Test User 2 and so on, with addresses that cannot receive mail |
| Passwords, tokens, API keys, IP addresses, sign-in records, sessions | Removed |
| Categories, piles and cards | Only what a visitor can see without signing in |
| Learning history and roles | Kept, on the made-up users |
| Uploaded pictures | Not included, so they show as missing |

**The texts themselves are not checked.** Read them for names before you share the copy.

Open it without touching your own development data:

```bash
DATABASE_URL="sqlite3:storage/dumps/<file>" bin/rails server
```

With Kamal, make the copy on the server, fetch it, then delete it there:

```bash
bin/kamal app exec --reuse "bin/rails db:dump_anonymized TO=storage/dumps/anonymized.sqlite3"
```

```bash
ssh -i <deploy key> deploy@<server> 'docker exec $(docker ps -q -f label=service=recall -f label=role=web) cat storage/dumps/anonymized.sqlite3' > storage/dumps/anonymized.sqlite3
```

```bash
bin/kamal app exec --reuse "rm storage/dumps/anonymized.sqlite3"
```

A new table stops the command until it is listed in `lib/dump_anonymizer.rb`. A new column in `users` is cleared until
it is listed there.

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 08:42 AM UTC*
