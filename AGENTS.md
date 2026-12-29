# AGENTS.md — recall

> **Single source of truth for all coding agents working on this project.**

This is the canonical project guidance for AI coding assistants, including Devin, Windsurf, Claude-compatible tools, and other repository-aware agents. Keep tool-specific instruction files as pointers to this document rather than duplicating these rules.

## Project Context

Recall is a Ruby on Rails application backed by SQLite.

- Ruby: `3.4.13` (see `.ruby-version`)
- Rails: `8.1.4.1`
- Solid Queue: `1.7.2`
- Solid Cable: `4.1.0`
- Rate limiting: Rails `rate_limit` (`RateLimited` concern), no Rack::Attack
- Caching: guest-only HTTP caching (`PublicCaching`), keyed fragment caching of list rows, 5-minute cached statistics; see `docs/caching.md`. Counters change without touching `updated_at`, so they belong in fragment keys
- Database: SQLite (files in `storage/`; FTS5 search through `activerecord-searchable`)
- Frontend: Bulma, Hotwire, Stimulus, Importmap, Dart Sass
- Tests: Rails/Minitest

For the complete dependency set, use `Gemfile` and `Gemfile.lock`. Do not infer dependency availability from memory.

## Required First Steps

Before changing code:

1. Read this file.
2. Check the working tree with `git status --short` and preserve unrelated user changes.
3. Read the relevant documentation linked below.
4. Search for existing implementations and tests before introducing new patterns.
5. Check nearby code for project conventions, callbacks, authorization, and error handling.

Do not reset, overwrite, or delete unrelated work.

## Knowledge Base (engineering memory)

Durable decisions and research live in the Knowledge Base MCP shelf `engineering-memory`
(`~/knowledge_bases/engineering-memory`). Search it before re-deriving a decision, and follow the
`knowledge-base-mcp-usage` skill:

- Retrieve with `retrieve_knowledge` (scope with `knowledge_base_name`, `hybrid` for identifiers, small `k`).
- Add knowledge as one new standalone Markdown note with `add_document`; do not edit large existing notes
  (it forces a full reindex) and do not call `reindex_knowledge_base` routinely.
- Reusable agent behaviour belongs in a skill, not in the knowledge base.
- Project decisions are also kept in `docs/decisions/` (latest: `2026-12-spaced-repetition-fsrs.md`).
  If the MCP tools are not connected in a session, write the note there and add it to the shelf later.

## Canonical Documentation

Use these documents instead of copying their content into new instruction files:

- [Development setup and workflows](README.development.md)
- [Contribution and quality standards](CONTRIBUTING.md)
- [Dependency inventory](docs/gems.md)
- [Testing strategy and current results](docs/tests.md)
- [Environment variables](docs/configuration.md)
- [Security policy](SECURITY.md)
- [Solid Queue configuration](docs/solid-queue.md)
- [Import/export authorization](docs/import-export-authorization.md)
- [Database](docs/database.md)
- [Caching rules](docs/caching.md)
- [Documentation index](docs/README.md)
- [Project decisions](docs/decisions/)

When documentation conflicts with the code, verify the code and update the stale documentation as part of the task when appropriate.

## Skills

Project skills live in `.agents/skills/<name>/SKILL.md`. Each holds the workflow, pitfalls and tests for one part of
the app. Read the matching one before changing that part, also when your tool does not load skills by itself.

| Skill | Covers |
|-------|--------|
| [recall-content](.agents/skills/recall-content/SKILL.md) | Category types, categories, piles and cards: publication, counters, slugs, order, rich text, images, migrations |
| [recall-search](.agents/skills/recall-search/SKILL.md) | FTS5 search, search indexes, case-insensitive comparison |
| [recall-learning](.agents/skills/recall-learning/SKILL.md) | Spaced repetition, study queues, ratings, practice |
| [recall-access](.agents/skills/recall-access/SKILL.md) | Sign-in, abilities, roles, rate limits, CSP, new controller actions |
| [recall-import-export](.agents/skills/recall-import-export/SKILL.md) | CSV, JSON and XML |
| [recall-caching-realtime](.agents/skills/recall-caching-realtime/SKILL.md) | List rows, cache keys, guest caching, live updates |
| [recall-jobs](.agents/skills/recall-jobs/SKILL.md) | Background and recurring jobs |
| [recall-ui](.agents/skills/recall-ui/SKILL.md) | Views, icons, styles, pagination, translations, JavaScript |
| [recall-deploy](.agents/skills/recall-deploy/SKILL.md) | Production, environment variables, backups |
| [recall-gems](.agents/skills/recall-gems/SKILL.md) | Which skill covers which gem, patches on gems, upgrades, generated documents |
| [recall-testing](.agents/skills/recall-testing/SKILL.md) | Writing and running tests |

- `.claude/skills` is a symbolic link to `.agents/skills`, because Claude Code does not read `.agents/`.
- Reusable language and framework skills (`ruby`, `ruby-on-rails`, `turbo`, `stimulus`, `bulma`) live in `~/.agents/skills/`.
- Keep skills short: link to `docs/` instead of copying from it. Add a new skill to the table above.

## Development and Verification Commands

Use repository binstubs and Bundler so commands run against the locked dependencies:

```bash
bundle install
bin/rails db:migrate
bundle exec rails test
bin/rails test:system
./bin/check-tests
./bin/check-quality
./bin/check-security
./bin/check-all
bundle exec rake solid_queue:check
```

For focused work, run the smallest relevant test first, then run the full suite before finishing. The current full suite is expected to pass with 0 failures and 0 errors.

Start the Solid Queue supervisor with:

```bash
bin/jobs
```

Do not start background workers during tests unless the test explicitly requires them.

## Coverage (SimpleCov)

`test/test_helper.rb` starts SimpleCov (`"rails"` profile, branch coverage enabled) whenever `COVERAGE` is unset or `"1"`. Two settings matter for how coverage accumulates across runs:

- `command_name "test-#{Process.pid}"` — gives every `bin/rails test` invocation a unique SimpleCov command name. Without this, SimpleCov's `CommandGuesser` assigns the same generic name (`"Unit Tests"`) to every run, and `SimpleCov::ResultMerger` overwrites the prior run's entry instead of merging it. With a unique name, running one test file and then another **accumulates** coverage in `coverage/.resultset.json` instead of one run erasing the other's data. Parallel workers from `parallelize(workers:)` still merge correctly under this scheme (the `"rails"` profile's `merge_subprocesses true` appends a subprocess suffix to whichever command name is active).
- `merge_timeout 86_400` — keeps accumulated resultset entries for 24 hours so sequential single-file runs during a work session merge into the final report.

Implication: local coverage numbers can lag behind deletions/refactors for up to `merge_timeout` seconds, since old runs' data stays unioned into the report. Run `bundle exec simplecov clean` manually if you need a fresh baseline; do not add automatic `simplecov clean` steps before every test run in CI or the Makefile, since that defeats the accumulation this config is built for.

## Coding Guidelines

- Follow existing Rails, Ruby, Minitest, ERB, and JavaScript conventions.
- Prefer small, focused changes over broad refactors.
- Reuse existing models, services, concerns, helpers, and partials.
- Preserve existing comments; do not add or remove comments unless the task requires it.
- Keep authorization checks intact. Review CanCanCan abilities for new actions and resources.
- Use existing error boundaries and logging patterns. Never log passwords, tokens, credentials, or other secrets.
- For database changes, add migrations and consider SQLite indexes, integer ids, foreign keys, counters, and production migration safety.
- For Action Text, use the `has_rich_text` associations and `action_text_rich_texts`; do not assume cards have `front_id` or `back_id` columns.
- For Solid Queue, keep `config/queue.yml`, `config/recurring.yml`, `config/initializers/solid_queue.rb`, and `db/queue_schema.rb` consistent.
- For user-facing behavior, update or add controller, integration, system, or service tests as appropriate.

## Testing Expectations

For a bug fix:

1. Reproduce the failure with a focused test or command.
2. Identify the root cause.
3. Add or adjust a regression test when the existing test is incorrect or incomplete.
4. Implement the smallest correct fix.
5. Run the focused test and then the full suite.

Tests that seed or truncate shared real-world data must not interfere with other tests through parallel execution. Follow the existing integration-test pattern for isolation.

## Security and Safety

- Treat all user input as untrusted.
- Copies of the old database (`*.sqlite`) hold private data from the old site. Never commit them, quote them or copy them into tests or docs; use `db/seeds/sample/`.
- Do not commit secrets, credentials, private keys, database dumps, or local environment files.
- Do not weaken authentication, authorization, rate limiting, CSP, or audit logging to make tests pass.
- Do not run destructive database commands, remove files, rewrite git history, force-push, or alter deployment/security policy without explicit user approval.
- Never use real credentials in tests or examples.

## Git and Change Hygiene

- Do not commit or push unless the user explicitly asks.
- `VERSION` changes only with a release (`bin/rails 'version:bump[patch]'`), and pushing a version tag publishes one: do both only when asked ([steps](CONTRIBUTING.md#-releases)).
- Before proposing a commit, review `git status`, the diff, and relevant tests.
- Keep generated files and documentation changes limited to what the task requires.
- Mention unrelated pre-existing changes rather than modifying them.

## Documentation Rules

- Keep `AGENTS.md` canonical.
- Keep `CLAUDE.md` and other tool-specific files as short references to this document.
- Name files in `docs/` in lowercase with hyphens (`solid-queue.md`). Only standard root files such as `README.md` use capitals.
- Link to other documents with relative paths. Add each new document to `docs/templates/index.md.erb`.
- Link to existing documentation instead of repeating setup, security, testing, or deployment instructions.
- Update documentation when commands, versions, configuration paths, or operational behavior change.
- Do not present generated historical reports as current results.
- Docs generated from `docs/templates/` are updated in the template and regenerated with `make update-readmes`.
- Update the matching skill in `.agents/skills/` when a rule or workflow it describes changes. See [Skills](#skills).
