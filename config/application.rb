require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Recall
  # Main application class for the Recall flashcard application
  # Configures Rails settings and middleware for the application
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Throttling is on everywhere except the test suite, which turns it on for the tests that cover it.
    config.x.rate_limiting = true

    # English is the base language; Danish is the second. rails-i18n supplies the framework texts.
    config.i18n.available_locales = %i[en da]
    config.i18n.default_locale = :en
    config.i18n.fallbacks = [ :en ]

    # db/schema.rb is the source of truth (SQLite).
    config.active_record.schema_format = :ruby

    # Use Rack::Deflater to enable compression
    config.middleware.use Rack::Deflater

    # Use Rack::Attack for rate limiting and attack protection

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])


    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
