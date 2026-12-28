source "https://rubygems.org"

gem "rails", "~> 8.1.2"
# Ensure propshaft is present
gem "propshaft"

# Use SQLite as the database for Active Record
gem "sqlite3", ">= 2.1"
# Full-text search with SQLite FTS5
gem "activerecord-searchable", "~> 0.1.2"
# Use csv for data import/export (required by Ruby 3.4+)
gem "csv"
# Load environment variables from .env files
gem "dotenv-rails", groups: [ :development, :test ]
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Authentication
gem "devise", "~> 5.0.0"
# Optional two-step sign-in with a code from an app, and the QR code that sets it up
gem "devise-two-factor", "~> 6.4"
gem "rqrcode", "~> 3.2"
# Records errors in their own database; admins read them under /admin/errors.
gem "rails_error_dashboard", "~> 0.18.1"
# Authentication i18n
gem "devise-i18n", "~> 1.16.0"
# Rails framework translations (dates, numbers, errors, plurals)
gem "rails-i18n", "~> 8.0"
# Authorization
gem "cancancan"
# Pagination
gem "pagy"
# Background jobs
gem "solid_queue"
# Solid Cable for Action Cable (replaces Redis)
gem "solid_cable", "~> 4.0"
# Solid Cache for durable database-backed caching
gem "solid_cache", "~> 1.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Bulma CSS framework
gem "bulma-rails", "~> 1.0.4"
gem "dartsass-rails", "~> 0.5.1"

# lucide
gem "lucide-rails", "~> 0.7.1"

# counter culture
gem "counter_culture", "~> 3.2"

# Act as list replacement
gem "positioning"

# Spaced repetition (FSRS-6). Pinned: FsrsScheduler is checked against reference data for this version
gem "fsrs_ruby", "1.0.0"

# FriendlyID for human-readable URLs
gem "friendly_id", "~> 5.6"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", "~> 1.25", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem "image_processing", "~> 2.3"
# Loaded by Active Storage when it is needed; requires the libvips system library.
gem "ruby-vips", "~> 2.3", require: false

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", "~> 8.0", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false

  # Security audit for gem dependencies
  gem "bundler-audit", require: false

  # Code smell detection
  gem "reek", require: false

  # Translation management and static analysis
  gem "i18n-tasks", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # annotation
  gem "annotaterb", "~> 4.24", require: false

  # Deployment (config/deploy.yml). Not needed inside the image, where it does not build.
  gem "kamal", "~> 2.13", require: false
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "selenium-webdriver",  "~> 4.46"
  # Code coverage reporting
  gem "simplecov", "~> 1.0", require: false
  gem "simplecov-cobertura", "~> 4.0", require: false
end
