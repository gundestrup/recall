---
title: "Recall: agent skill layout and documentation refresh"
tags: [recall, agents, skills, documentation, decisions]
---

# Recall agent skill layout and documentation refresh (2026-12-23)

## Agent skill layout

- Project-local agent skills live in `.agents/skills/` (neutral, cross-tool, read natively by Devin CLI). Global reusable skills live in `~/.agents/skills/`.
- `.devin/` keeps only Devin project configuration (`config.json`, `wiki.json`); those files have no neutral equivalent.
- Removed the untracked `.devin/skills/ruby` fork. It duplicated the global `ruby` skill, lacked the global runtime-version check and created two `ruby` skills in the session.
- Added `.agents/skills/recall-testing/SKILL.md`: Minitest workflow, parallel SQLite workers, seed-based test isolation, FTS5 fixture rebuilds, SimpleCov accumulation, rate limiting in test, authorization coverage and verification commands. It links to `AGENTS.md` and `docs/tests.md` instead of copying them.
- Project truth stays in `AGENTS.md` and `docs/`; reusable language/framework guidance stays in the global skills.

## Documentation refresh

- Docs now describe the current stack: Rails 8.1.4.1, Ruby 3.4.13, SQLite (FTS5 through `activerecord-searchable`), Solid Queue 1.7.2, Solid Cache 1.0.10, Solid Cable 4.1.0, Rails `rate_limit` and Bulma/Dart Sass. PostgreSQL, Rack::Attack, Tailwind, Blazer, PgHero and other removed gems are no longer presented as current.
- Template sources in `docs/templates/` were updated and regenerated through `lib/readme_template_renderer.rb`. Output mapping keeps `SOLID_QUEUE_CENTRALIZED_CONFIG.md`, `Scripts_Tasks.md` and `Stack_Database.md` as canonical filenames.
- Later the same month, all files in `docs/` got lowercase names: `solid-queue.md`, `scripts-and-tasks.md`, `database.md` and `import-export-authorization.md`.
- At the time, `docs/tests.md` and `docs/data/test_data_current.yml` recorded
  the verified `bundle exec rails test` run on 2026-12-23: 1130 runs, 4599
  assertions, 0 failures, 0 errors, 23 skips (parallel by default, 8 processes,
  101.37 seconds).
- Browser system tests run separately with `bin/rails test:system`; the
  verified run on 2026-12-23 with `PARALLEL_WORKERS=1` was 246 runs, 705
  assertions, 0 failures, 0 errors, 0 skips (251.99 seconds). Timing tests are
  opt-in with `PERFORMANCE_TESTS=1`.
- Removed stale RSpec, PostgreSQL, Redis, Capistrano and removed-gem references; fixed broken documentation links and added the current docs to the index.

## More project skills (2026-12-27)

- Added ten skills next to `recall-testing`: content, search, learning, access, import/export, caching and realtime,
  jobs, UI, deployment and gems. `AGENTS.md` lists them.
- They are divided by **function**, not by gem. Most changes touch several gems at once, and the general `turbo`,
  `stimulus`, `bulma` and `ruby-on-rails` skills already cover the frameworks. `recall-gems` maps each gem to its
  skill and lists the places where the app patches a gem.
- `.claude/skills` is a symbolic link to `.agents/skills`. Claude Code does not read `.agents/`, so it did not see
  `recall-testing` before.
- `.agents` and `.claude` are in `.dockerignore`, like the other editor configuration.
- The claims about gem behaviour were checked against the installed versions, not taken from memory.
