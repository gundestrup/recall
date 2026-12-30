# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- CI sends only `coverage.xml` to Codecov, not `coverage.json` too.

## [1.0.1] - 2026-12-30

### Fixed

- The admin user search finds names and email addresses that contain `_` or `%`.

## [1.0.0] - 2026-12-29

### Added

- The search page shows the results while you type, without pressing Enter. It says that nothing was found only after a search.
- `bin/rails 'version:bump[patch]'` (or `minor`, `major`) raises the version in `VERSION`, dates
  the changelog and regenerates the docs, which read their gem versions from `Gemfile.lock`. Pushing the tag of the version publishes a GitHub release when all checks pass.
- `bin/rails db:import_old_site` brings users, categories, piles and cards over from an SQLite copy of the old site's
  database, made with DBeaver. `IMPORT_FILE` in `.env.local` names the file. It can run again with a newer file: it
  updates the read counts and keeps what was changed here. Accounts that were never activated are left out, unless they
  own a pile.
- `bin/rails db:dump_for_production` makes the first production database from the development database: all users and
  content, but no passwords, tokens or IP addresses. The sign-in page tells users from the old site to choose a new
  password. `bin/rails db:set_password` sets one from the terminal.
- Protection against false sign-ups: a hidden field that only programs fill in, and at most 100 sign-ups per day from all
  addresses together. Accounts have no public page and are not counted until the email address is confirmed.
- `bin/rails db:dump_anonymized` copies the database without personal data, for tests and demos.
- Optional two-step sign-in with a code from an authenticator app and one-time backup codes.
- At most 100 password reset, confirmation and unlock emails of each kind per day from all addresses together.
- Cloudflare Turnstile on the sign-up form, when `TURNSTILE_SITE_KEY` and `TURNSTILE_SECRET_KEY` are set.
- The account emails are sent in the background and retried, so a mail server that is down gives no error page.
- CI builds the Docker image, starts it and asks for pages.
- Sign-up no longer reveals whether an email address is registered; the owner gets an email instead.
- Warning emails when the password or email address of an account is changed.
- Deleting your own account needs your password.
- A `Permissions-Policy` header that switches off browser features the app does not use.
- Admins can make and revoke read-only API keys, ready for when an API or MCP server is opened.
- Errors are recorded in their own database, with the version and commit of the app, and shown to admins under `/admin/errors`
  (rails_error_dashboard).
- A privacy page, linked from every page. `CONTACT_EMAIL` adds an address for questions.
- Admins can close and open sign-up on the admin page.
- Accounts that are not confirmed within 31 days are deleted every night.
- Addresses of the old site, such as `/piles/show/12` and its feeds, lead to the new pages.
- A daily job updates the statistics SQLite uses to choose indexes.
- Deployment with Kamal (`config/deploy.yml`), with a database backup before each deploy.
- The owner of a pile reorders its cards by dragging the rows (`card-sort` Stimulus
  controller posts to `piles#sort`). The up and down buttons still work.
- `FitFsrsParametersJob` refits each user's FSRS-6 weights to their review
  history once a week, when the user has at least 500 reviews and the fit
  predicts their history better than the standard weights.
- The getting-started screenshots regenerate in CI after pushes to `master`
  that change views, styles, JavaScript or locales; a pull request opens when
  the AVIFs differ.
- A Content Security Policy in report-only mode. Browsers report what it would block to
  `/csp-violation-reports`, which writes it to the log; nothing is blocked yet.
- Icon-only buttons show their label as a tooltip on hover and keyboard focus (`tooltip`
  Stimulus controller), and `icon_tag` renders an icon in Bulma's container.
- Learning overview: the profile page shows its owner the weakest piles and the
  most forgotten cards, `/review` collects due cards across all piles, and the
  Learn button on a pile shows how many cards are waiting.
- A Learning page (`/info/learning`) explains the learning strategy, the ways to
  learn and what signing in adds, with screenshots of the rating and progress
  colors and a link to the paper behind FSRS. It replaces Help in the menu; the help text is
  now the last part of Getting started, which has a table of contents, and
  `/info/help` redirects there.
- Learn a whole category (due cards, then new cards at random) from the category
  page and list, and "Practice all", which shuffles every card and saves nothing.
- Spaced repetition on the learn page: signed-in users rate cards Again, Hard,
  Good or Easy (buttons or keys 1-4), and FSRS-6 (`fsrs_ruby`) schedules the
  next review. Due cards come first, then new cards. Every rating is logged in
  `card_reviews`. New cards default to 20 per pile and day; signed-in users can
  set their own limit (1-100) on the account page. Replaces the unused SM-2
  columns of `user_learnings`.
- Full internationalization: English (`en`, default) and Danish (`da`)
  UI translations across public pages, categories, piles, cards, admin and
  Devise views, including buttons, labels, status text and tooltips. Locale
  resolves via `?locale=`, saved user preference, then `Accept-Language`
  (`LocaleSwitching` concern) with English fallback; `i18n-tasks` keeps
  missing/unused keys and interpolation consistent.
- Iconized UI: Lucide icons from `config/icons_config.yml` on headings,
  metadata, tags, buttons, navigation and info pages, with em-based sizing
  so icons scale with adjacent text.
- Browser and installable-app icons: SVG/PNG favicons, an Apple touch icon and
  a `/manifest` web manifest served through Rails.
- Localized getting-started guide screenshots
  (`app/assets/images/getting_started/<locale>/`, AVIF) resolved per-locale
  with English fallback via `localized_image`; regenerated for all
  `I18n.available_locales` with `bundle exec rake screenshots:getting_started`
  (`lib/tasks/screenshots.rake`, capture system test in
  `test/system/getting_started_screenshots_test.rb`).
- CI pipeline (`.github/workflows/ci.yml`): test suite, browser system tests,
  security scanning (bundler-audit, Brakeman, importmap audit) and
  RuboCop/Reek quality gates on `master` and `develop`. Deployment stays
  outside CI and is handled by Kamal.
- Caching layers on Solid Cache (`docs/caching.md`): guest-only HTTP caching
  on public pages (`s-maxage=60`), keyed fragment caching of list rows
  (counters, parent slugs, `card.position`, locale and permission flags in
  the keys), and low-level caches for statistics (5 min), sitemap (1 h) and
  feeds (5 min). `bin/rails dev:cache` toggles caching in development.
- A small made-up sample in `db/seeds/sample` for new clones and CI. The data from the old site is private: it is
  ignored by git and Docker.
- Move up and Move down buttons on card rows reorder cards through the
  `positioning` gem and Turbo PATCH requests, with authorization supplied by
  CanCanCan.
- Signed-in users can override the standard FSRS-6 weights (21
  comma-separated numbers) in their account settings; a blank field uses the
  standard defaults.

### Fixed

- Someone who unpublished their own pile could not publish, change or delete it again. Owners now manage their piles and
  cards whether they are published or not. Importing still needs a published pile.
- Cards added with the quick form on a pile's page were never published. The form now has a box for it, which is ticked.
- A CSV file with empty columns at the end could not be imported, and texts such as "-5" came back from an export with an
  apostrophe in front.
- A link to the old site, such as `/cards/12`, could show another card whose title was that number.
- Changing the language after a refused form led to "page not found".
- The backup before a deploy used the volume `recall_storage` also when `SERVICE` gives it another name.
- Dragging a card to a new place showed the new order even when it was not saved. The page now shows the saved order.
- An empty `RAILS_MAX_THREADS=` in `.env.local` stopped the server from starting.
- The remaining SonarCloud findings: the intentional deviations (the CSP report controller's own base class and Active
  Storage's `key` column) carry `NOSONAR` reasons.
- The health page could answer 503 with the database as "disconnected" although it worked.
- A pile opened by its short address, `/piles/12`, gave an error. It now leads to the full address.
- The Docker image starts. The app's user could not read the files of the `fsrs_ruby` gem.
- Nokogiri is updated to 1.20.0, because 1.19.7 has known vulnerabilities.
- Cards from the old site with a head of more than 200 characters can be moved, published and edited again. Moving or
  publishing one ended in a server error.
- The publish checkbox goes back when the change could not be saved.
- Adding or renaming a card to a head that is already in the pile, or a pile to a name that is already in the
  category, shows an error in the form instead of a server error. Upper and lower case count as the same.
- When a pile moves to another category, or a category to another type, the card and pile counts move along.
- Danish error messages and labels use Danish field names, such as "Overskrift er allerede brugt" instead of
  "Head er allerede brugt".
- A reserved word such as "New" is refused with "Head is reserved" or "Name is reserved" instead of
  "Friendly is reserved".
- Thruster, which starts Puma in the Docker image, no longer shows a cached guest page to a signed-in user, or the feed
  page of a signed-in user to others. Publicly cached pages now send `Vary: Cookie`.
- A pile or card is only shown below its own category and pile. An address with the wrong parents gives 404, and no
  longer shows the name of an unpublished category. Two cards with the same slug no longer hide each other.
- Resting the pointer on Learn or on a language no longer counts a use or changes the saved language.
- One visitor's `?locale=` no longer ends up in the cached list rows and the cached sitemap that others get.
- The home and statistics pages run no queries while the statistics are cached, and card lists and exports no longer
  run queries for every card.
- A unique index on `users.email` stops two sign-ups at the same moment from using the same address.
- `/health` answers 503 when a check fails, and shows the real uptime instead of always one hour.
- `admin:slugs_generate` only fills in missing slugs. It gave every record a new slug, which could break links.
- Importing a file with many duplicate names no longer fails after the cards are saved. The message now lists the
  first new names. CSV and JSON files that start with a byte order mark, as Excel writes them, can be imported.
- A missing record shows the "Error 404" page instead of an empty one.
- Dates in the RSS feeds use the format RSS requires.
- A search without results always suggests categories, also when it starts from another page than Search.
- The admin area reads the disk usage of the server, and an invalid change of a user answers 422.
- Models are annotated after a migration instead of before it, and only in development.
- Jobs queued inside a database transaction wait until it commits, so they no longer
  start before their data is saved.
- The container prepares the database also when Puma is started without Thruster.
- Escape closes the navbar and language menus.
- The account page heading says "Edit account" instead of "Title", and Delete on the card page is
  a real button.
- Buttons with text no longer show a browser tooltip that repeats it.
- Pages no longer flash light before dark mode loads, and the dark mode button
  no longer shows both icons for a moment.
- Delete, sign-out, promote and truncate controls are real buttons in a form
  instead of links. Cached rows leave out the form token.
- Arrow keys no longer leave the page while someone is typing in a field, which
  discarded a half-written card.
- Danish UI text is proofread, especially button and tooltip labels; save
  buttons no longer show "new Create new resource".
- Icon size classes work inside Bulma's `.icon` containers.
- The admin log viewer no longer marks "0 errors" as an error, and marks
  "completed successfully" as a success.
- `LICENSE` now contains the verbatim AGPL-3.0 text (the previous
  file was a paraphrased copy), and README/docs license references
  corrected from MIT to AGPL-3.0-or-later.
- N+1 queries on cache-miss paths fixed with `includes` on
  piles/cards/feeds; `card.position` added to the card-row fragment key so
  `piles#sort` invalidates cached rows (`docs/caching.md`).
- Password reset, confirmation and unlock forms no longer reveal whether an
  email address has an account (`config.paranoid = true`).
- Navbar links no longer carry a `title` tooltip that only repeats the visible
  link text.

### Changed

- The CSV, JSON and XML imports share their saving, renaming and counting code. They behave as before.
- The site is now called iReCALL, not ReCALL, in the pages, page titles, emails, feeds and new two-step sign-ins.
- The text editor loads only on pages where cards are written. It is larger than all other scripts together, and every
  page loaded it before. Its default styles now come from the Trix gem instead of a copy.
- A checkbox alone publishes and unpublishes. The "Save" button next to it is gone, because it changed the state too,
  even when the checkbox was not touched.
- Account emails are in the language of the page, and the message about a refused picture is translated.
- `db:seed` only fills an empty development database with the made-up sample, and never replaces data. The tasks
  `db:export_current_seeds` and `db:load_current_seeds` and the setting `SEED_DATA` are gone.
- Five database migrations became one. The database itself is the same.
- The rake tasks `test:unit`, `test:browser`, `test:smoke`, `test:performance` and `test:all`, `db:force_annotate`,
  `db:remove_annotations` and three partial counter tasks are gone. Use `bin/rails test` and `bin/rails test:system`.
- The `tzinfo-data` gem, which only Windows needs, is gone.
- The log of sign-in attempts and the `authtrail` gem are gone.
- CI writes the coverage file that it sends to Codecov. The file was missing.
- Loading the seed data is all or nothing. An error stops it and leaves the database as it was.
- Git and Docker ignore database files and `backups/` wherever they lie.
- Import files may be at most 5 MB, and a search shows at most 50 results of each kind.
- New passwords must be at least 12 characters
  (`config.password_length = 12..128`).
- Confirmation and unlock emails are limited to 3 of each per hour per IP address, like password resets.
- The columns of `user_preferences` that nothing read are gone: `auto_advance`, `theme`, `language` and
  `default_interval_days`. The theme lives in `localStorage` and the language on `users.locale`.
- The history of YJIT measurements (`yjit_stats`, the startup capture and the collector threads) is gone; the admin
  page shows the live runtime numbers instead. Every start of the app added a row and nothing removed them.
- Removed dead pages and code: `GET /categories/list` and `GET /admin/list` (admin-only duplicates of the category
  index and of user management), the `/admin/dashboard` alias, the `CategoriesType` model alias, `Ownable#owner?`
  and the unused `IconConfig::ACTIONS`/`CATEGORIES` constants.
- `config/deploy.yml` reads `SERVICE` from `.env.local` for the service, image and storage volume names.
- The browser tests that only opened a page now check what it shows and does. Chrome's warning about leaked passwords,
  which took clicks away from the tests, is switched off.
- Removed methods that nothing used from the models, `ApplicationJob` and `Searchable`, and the task
  `admin:setup_dev_password`, whose password had become too short. `db:set_password` replaces it.
- Removed files that nothing used: old views and feeds of piles, categories, cards and the admin area, the PWA
  templates, `NotificationMailer`, `UserMailer`, `CleanupJob`, `HealthCheckJob`, `PopularityUpdateJob` and the
  `LoginAuthenticatable` sign-in strategy.
- Removed unused image files (keeping `webmasterATmednoteDK*`) and the legacy
  pile print templates; `prawn` was not installed, so no dependency had to be
  removed.
- The admin dashboard no longer reads three whole log files on every visit; nothing showed them.
- Removed 34 unused view helper methods, the helper modules left empty by this, the
  unused `StatusBadgePresenter` and the unused `pile-navigation` Stimulus controller.
- Renamed `AI_INSTRUCTIONS.md` to `AGENTS.md` following the [agents.md](https://agents.md) open convention. `AGENTS.md` is now the single source of truth for all coding agents. `CLAUDE.md` points to it, and `.windsurf/rules/ai-instructions.md` was removed.
- The database is SQLite with FTS5 search (`activerecord-searchable`), integer primary keys and separate Solid Cache, Queue and Cable files in `storage/`. PostgreSQL was tried during the rebuild but never put into use. Its old migrations, scripts and docs have been deleted. See `docs/decisions/2026-12-gems-sitemap-rate-limit.md` and `docs/database.md`.
- Replaced Rack::Attack with Rails `rate_limit` through the `RateLimited` concern.
- Production secrets simplified to a single `SECRET_KEY_BASE` environment
  variable; the encrypted `config/credentials.yml.enc` and `config/master.key`
  are gone, so `RAILS_MASTER_KEY` is no longer needed by Kamal, Docker or CI.
- Deployment settings moved to one committed `.env.example` copied to
  `.env.local`: `APP_HOST` (renamed from `RECALL_HOST`) plus `ALLOWED_HOSTS`
  now drive both `config.hosts` authorization in production and kamal-proxy's
  `hosts` list, and optional SMTP and health-check settings are only passed
  to the container when they are set. Removed the obsolete
  `.env.production.erb` template and unused variables from
  `.env.development.erb`.
- Removed Thruster; Puma serves directly in development and in the Docker
  image (port 3000), with Caddy and kamal-proxy handling TLS and compression
  in production, matching gundestrup.net. Deleted `bin/thrust`, the broken
  `config/initializers/thruster.rb` placeholder and the unused `THRUSTER_*`
  environment variables; `docker-compose.yml` now exposes Puma on port 3000.
- Removed Blazer, PgHero, Notable, Logstasher and the QA gems `fasterer`, `rails_best_practices`, `flay`, `flog` and `bullet`; added guest-only HTTP caching, keyed fragment caching and cached statistics (`docs/caching.md`).
- Refreshed documentation for Rails 8.1.4.1, Ruby 3.4.13, SQLite, Solid Queue 1.7.2 and the current test suite; generated docs now come from updated templates in `docs/templates/`.
- Moved the project-local agent skill to `.agents/skills/recall-testing/` and removed the `.devin/skills/ruby` fork. See `docs/decisions/2026-12-agent-skills-and-documentation.md`.
- Cleaned up the documentation: removed three outdated test readmes, corrected outdated facts, and kept test results only in `docs/tests.md`.
- Feeds moved from `CategoriesController` to `FeedsController`, with JSON, XML and RSS for all published
  categories (`/feeds`) or one category (`/feeds/category/:id`). Only published content is included.
- `toggle_published!` on `Category`, `Pile` and `Card` replaces the logic in the `TogglePublishable` concern.
- Removed unused code from helpers, controllers and models.
- Removed `scripts/setup_cron_jobs.sh`, which called a class that no longer exists. Recurring jobs run through `config/recurring.yml`.

## [Previous Releases]

- User authentication and authorization with Devise and CanCanCan
- Category, pile and card management
- Search with filtering
- Publishing with access control
- Real-time updates with Turbo
- Responsive design (originally Tailwind CSS, now Bulma)

[Unreleased]: https://github.com/gundestrup/recall/compare/v1.0.1...master
[1.0.1]: https://github.com/gundestrup/recall/releases/tag/v1.0.1
[1.0.0]: https://github.com/gundestrup/recall/releases/tag/v1.0.0
