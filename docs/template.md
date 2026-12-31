<!-- Generated from docs/templates/template.md.erb. Edit the template, then run `make update-readmes`. -->

# Template System Documentation

This document describes the template system used for generating documentation in the recall application.

## 🎯 Overview

The template system generates documentation from ERB templates using test data from `docs/data/test_data_current.yml`. `lib/readme_template_renderer.rb` renders the templates; `lib/test_statistics_updater.rb` collects test results and can regenerate the documentation.

## 📁 Template Structure

```
docs/templates/
├── README.md.erb                 # Main project README
├── README.development.md.erb     # Development guide
├── README.*.md.erb               # Documentation in docs/
├── index.md.erb                  # docs/README.md
├── template.md.erb               # This documentation
└── shared/
    ├── _status_section.md.erb
    ├── _test_table_section.md.erb
    ├── _testing_section.md.erb
    └── _footer_section.md.erb
```

## 🔧 Core Components

### Template Renderer (`lib/readme_template_renderer.rb`)

- `regenerate_all_readmes` discovers `README*.erb`, `index.md.erb` and other top-level `*.md.erb` templates (excluding partials and `shared/`) and renders each one.
- `generate_readme_from_template(filename)` renders one template and writes its output.
- Output mapping:
  - `README` → `README.md` (root)
  - `README.development` → `README.development.md` (root)
  - `index` → `docs/README.md`
  - `README.scripts_tasks` → `docs/scripts-and-tasks.md`
  - `README.solid_queue` → `docs/solid-queue.md`
  - `README.stack_database` → `docs/database.md`
  - other `README.<name>` → `docs/<name>.md`
  - other `<name>` → `docs/<name>.md`
- Template update timestamps are recorded in `docs/data/template_updates.yml`.

### Template Variables

From `docs/data/test_data_current.yml`:

```ruby
"status" => "✅ **TEST SUITE PASSING** - No failures or errors"
"test_runs" => 1167
"test_assertions" => 7461
"failures" => 0
"errors" => 0
"skips" => 20
"success_rate" => 98.3
"database" => "SQLite 3 (FTS5)"
"current_time" => "December 31, 2026 at 12:20 PM UTC"
"template_updated_at" => "December 31, 2026 at 12:20 PM UTC"
```

`ruby_version` comes from `.ruby-version` and `rails_version` from `Gemfile.lock`. Also available: `status_message`, `home_url`, `docs_url`, `dev_url`, `security_url`, `contributing_url`, `unit_tests`, `system_tests`, `controller_tests`, `integration_tests`, `mailer_tests`, `channel_tests`, `service_tests`, `test_summary` and `application_name`.

### Helper Methods

```erb
<%= gem_version("puma") %>         # a gem's version in Gemfile.lock; never type one in by hand
<%= render_status_section %>      # latest full-suite result
<%= render_footer_section %>      # older footer, not used now: templates end with a link to the index
<%= render_test_table_section %>  # latest full-suite result table
```

## 📝 Template Syntax

### Basic ERB

```erb
<%= rails_version %>
```

### Literal ERB in Code Examples

Escape literal ERB tags with `<%=` so the renderer leaves them for the generated document:

```erb
<%= t(".title") %>
```

### Partials

```erb
<%= render_status_section %>
```

It renders the "Latest Test Run" block. Only [tests.md](tests.md) uses it, so test results live in one place.

## 🚀 Usage

```bash
# Regenerate all README/docs from templates using existing test data
ruby lib/test_statistics_updater.rb update-readmes-only

# Or through Make
make update-readmes

# Run the test suite and update docs/data + READMEs
make update-stats
```

`lib/test_statistics_updater.rb` reads `.test_output_cache.txt` when present (written by `bin/check-tests`), otherwise it runs `bundle exec rails test`.

## 📋 Template Categories

### Root Files

- `README.md.erb` → `README.md`
- `README.development.md.erb` → `README.development.md`

### Documentation Files

- `README.authentication.md.erb` → `docs/authentication.md`
- `README.backup.md.erb` → `docs/backup.md`
- `README.configuration.md.erb` → `docs/configuration.md`
- `README.gems.md.erb` → `docs/gems.md`
- `README.helpers.md.erb` → `docs/helpers.md`
- `README.icon.md.erb` → `docs/icon.md`
- `README.quality.md.erb` → `docs/quality.md`
- `README.scripts_tasks.md.erb` → `docs/scripts-and-tasks.md`
- `README.solid_queue.md.erb` → `docs/solid-queue.md`
- `README.stack_database.md.erb` → `docs/database.md`
- `README.statistics.md.erb` → `docs/statistics.md`
- `README.stimulus.md.erb` → `docs/stimulus.md`
- `README.tests.md.erb` → `docs/tests.md`

### Specialized Files

- `template.md.erb` → `docs/template.md` (this documentation)
- `index.md.erb` → `docs/README.md`

### Shared Partials

- `shared/_status_section.md.erb` — latest full-suite result
- `shared/_footer_section.md.erb` — older footer navigation (not used now)
- `shared/_test_table_section.md.erb` — test result table
- `shared/_testing_section.md.erb` — reusable testing summary

## 🛠️ Development

### Adding a New Template

1. Create `docs/templates/README.feature.md.erb`.
2. Use ERB variables and helper methods.
3. Add an entry to `OUTPUT_FILENAMES` in `lib/readme_template_renderer.rb` if the output name differs from the default lowercase mapping.
4. Run `ruby lib/test_statistics_updater.rb update-readmes-only` to test.

### Adding a New Partial

1. Create `docs/templates/shared/_feature_partial.md.erb`.
2. Render it from the renderer (add a helper method if needed) and reference it in templates.

## 📚 Additional Resources

- [Rails ERB Documentation](https://guides.rubyonrails.org/layouts_and_rendering.html)
- [ERB](https://github.com/ruby/erb) — template engine
- [YAML](https://yaml.org/) — data format

---

[Documentation Index](README.md) · *Last updated: December 31, 2026 at 12:20 PM UTC*
