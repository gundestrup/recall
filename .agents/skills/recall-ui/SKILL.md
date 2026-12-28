---
name: recall-ui
description: Use when changing views, styles, icons, buttons, forms, pagination, translations or JavaScript in the Recall Rails app — Bulma and Dart Sass, Lucide icons (lucide-rails), IconsHelper, pagy 43, English and Danish i18n, Stimulus controllers, importmap and Propshaft.
---

# Recall User Interface

Canonical documents: `docs/icon.md`, `docs/helpers.md`, `docs/stimulus.md`, and the i18n section of `README.development.md`. General skills: `bulma`, `stimulus` and `turbo`. If the page has list rows, also use `recall-caching-realtime`.

## Workflow

1. Look for an existing helper or shared partial (`app/views/shared/`) before writing markup.
2. Write all text with `t(...)`, in both `config/locales/en.yml` and `config/locales/da.yml`. A field that is validated also needs a Danish name under `activerecord.attributes` in `da.yml`, for error messages and labels; Rails makes the English one. In both files, name `friendly_id` after the field the slug comes from, because reserved words such as "new" give an error on it.
3. Check the page in light and dark theme, in both languages, and on a narrow screen.
4. Run `bundle exec i18n-tasks missing` and `bundle exec i18n-tasks check-consistent-interpolations`. Neither the tests nor CI run them.

## Icons and buttons

- Use `icon_tag`, `icon_label`, `action_button`, `action_icon_button` and `submit_button`. Do not write `<svg>` or Bulma button classes by hand.
- Use the names in `config/icons_config.yml`. A new icon needs all five keys there (`lucide`, `bg`, `text`, `tooltip`, `category`) or the app does not start. It also needs `tooltips.<name>` in both languages.
- An icon-only button shows its `aria-label` as a tooltip. Do not add a `title`.
- An action that changes data gets `method:` and becomes a real form button. Links only navigate.

## Styles

- The CSS framework is Bulma 1. There is no Tailwind and no Node.js. Use Bulma classes and `--bulma-*` variables, so that the dark theme works.
- Edit `app/assets/stylesheets/application.scss`, never `app/assets/builds/`. Compile with `bin/rails dartsass:build`; `bin/dev` watches for changes.

## Pagination (pagy 43)

The API differs from older versions and most examples online: no `Pagy::Backend`, `Pagy::DEFAULT` or `pagy_bulma_nav`.

```ruby
@pagy, @cards = pagy(:offset, scope, limit: 20)
```

```erb
<%= render "shared/pagination", pagy: @pagy %>
```

## Translations

- Lazy keys (`t(".title")`) follow the file's path. Moving a partial changes its keys. Inside a `render layout: "…" do` block, write the whole key: `.title` is looked up in the layout there, not in the file. A missing text raises an error in the tests.
- Plurals use `count:` with `one` and `other`.
- `i18n-tasks unused` also reports keys that are built at run time. Search before deleting, and mark such keys with `<%# i18n-tasks-use t('...') %>`.
- Generated links keep `?locale=` only when the user chose it in the address. Do not add `locale:` to paths yourself.

## JavaScript

- Controllers in `app/javascript/controllers/` load automatically. Add packages with `bin/importmap pin`, not npm.
- Do not add inline scripts (see the Content Security Policy in `recall-access`). `theme.js` is loaded separately and must stay a blocking script.
- `card-reveal` and `keyboard-navigation` listen for keys on the whole document. Check for clashes when adding shortcuts.
- Document a new controller in `docs/templates/README.stimulus.md.erb`.

## Forms

- Render a failed form with `status: :unprocessable_content`, otherwise Turbo ignores it. Redirect after success.
- Show errors with `shared/_form_errors`.

## Tests

`test/helpers/icons_helper_test.rb`, `test/system/{stimulus_controllers,navigation_links,language_preference}_test.rb`, `test/integration/{locale_switching,navbar_active_state,danish_field_names}_test.rb`. Run system tests with `bin/rails test:system`.
