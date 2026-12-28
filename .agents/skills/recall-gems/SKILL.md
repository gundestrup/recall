---
name: recall-gems
description: Use when adding, upgrading, replacing or removing a gem in the Recall Rails app, or to find which skill and which code belong to a gem. Covers the app's patches on gems, pinned versions, JavaScript pins and the documents that list versions.
---

# Recall Gems

`Gemfile` and `Gemfile.lock` are the truth, and `docs/gems.md` describes each gem. Read the installed version's source (`bundle show <gem>`) instead of trusting memory: several gems here are new or have changed their API.

## Which skill covers which gem

| Gems | Skill |
|---|---|
| `counter_culture`, `positioning`, `friendly_id`, `image_processing`, `ruby-vips` | `recall-content` |
| `sqlite3`, `activerecord-searchable` | `recall-search` |
| `fsrs_ruby` | `recall-learning` |
| `devise`, `devise-i18n`, `devise-two-factor`, `rqrcode`, `rails_error_dashboard` (its CSP and login are set in its initializer; after an upgrade run `bin/rails generate rails_error_dashboard:install --no-interactive` (keeps the initializer and route, copies only new migrations to `db/error_dashboard_migrate`), then `bin/rails db:migrate`, and read the gem's upgrade guide), `cancancan`, `brakeman` | `recall-access` |
| `csv` (and Nokogiri and Builder, through Rails) | `recall-import-export` |
| `solid_cache`, `solid_cable`, `turbo-rails` | `recall-caching-realtime` |
| `solid_queue` | `recall-jobs` |
| `bulma-rails`, `dartsass-rails`, `lucide-rails`, `pagy`, `importmap-rails`, `stimulus-rails`, `propshaft`, `rails-i18n`, `i18n-tasks` | `recall-ui` |
| `kamal`, `puma`, `bootsnap`, `dotenv-rails` | `recall-deploy` |
| `capybara`, `selenium-webdriver`, `simplecov`, `simplecov-cobertura` | `recall-testing` |
| `rubocop-rails-omakase`, `reek`, `bundler-audit`, `annotaterb`, `debug`, `web-console` | `docs/quality.md` |

## Code that depends on a gem's internals

An upgrade can break these without an error at boot. Compare the patched method with the new version, then run the test.

| Gem | Our code | Test |
|---|---|---|
| `activerecord-searchable` | `config/initializers/searchable.rb` replaces `QueryBuilder#sanitize_query` | `test/unit/concerns/searchable_test.rb` |
| Rails SQLite adapter | `config/initializers/sqlite_unicode.rb` extends `configure_connection` and `case_insensitive_comparison` | `test/models/role_test.rb`, `test/unit/concerns/searchable_test.rb` |
| `cancancan` | `config/initializers/cancancan.rb` replaces `ActiveRecordAdapter.find` | `test/unit/cancancan_loading_test.rb`, `test/controllers/category_types_controller_test.rb` |
| Active Storage | `config/initializers/active_storage.rb` adds checks to `DirectUploadsController` | `test/integration/card_images_test.rb` |
| `lucide-rails` | `IconsHelper#lucide_icon` calls the gem's method of the same name | `test/helpers/icons_helper_test.rb` |
| `fsrs_ruby` | Pinned to 1.0.0 and used only in `FsrsScheduler` | `test/services/fsrs_scheduler_test.rb` |

## Upgrading

1. Check `git status`, and upgrade one gem or one related group at a time: `bundle update <gem> --conservative`.
2. Read the changelog between the two versions.
3. Check the table above, then run that skill's tests, `bundle exec rails test` and `./bin/check-security`.
4. For `solid_queue`, `solid_cache` and `solid_cable`, check for new migrations and compare `db/*_schema.rb`.
5. For Rails, also review `config/initializers/new_framework_defaults_8_1.rb`.
6. Update the version in `docs/templates/README.gems.md.erb`. For Rails, Solid Queue and Solid Cable, also update `AGENTS.md`.
7. Regenerate the document (below) and add a line to `CHANGELOG.md` if users or developers will notice.

JavaScript packages are not gems: use `bin/importmap outdated`, `bin/importmap pin` and `bin/importmap audit`. Turbo and Stimulus come with their gems.

## Adding or removing

- First check that Rails or an existing gem cannot do it. `docs/decisions/` explains why several gems were removed; do not bring them back without reading it.
- Put the gem in the smallest group that works, with a comment that says why.
- When removing one, search for its initializer, configuration, tasks, tests and mentions in the documents.
- Update the gem table in this skill.

## Generated documents

Gem versions in them come from `Gemfile.lock` through `gem_version("name")`. A release (`version:bump`) regenerates them; after a gem upgrade you can run `make update-readmes` yourself; never type a version in. `AGENTS.md`, `CONTRIBUTING.md` and `SECURITY.md` are written by hand and repeat a few versions.

Files that start with "Generated from docs/templates/" are overwritten, so edit the template. `make update-readmes` renders all of them and changes the "Last updated" line in each. To render only one:

```bash
ruby -r ./lib/readme_template_renderer -e 'ReadmeTemplateRenderer.new.generate_readme_from_template("README.gems")'
```
