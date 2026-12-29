# frozen_string_literal: true

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = ENV["CI"].present?
  config.public_file_server.enabled = true
  config.consider_all_requests_local = true

  config.action_controller.perform_caching = true
  config.cache_store = :null_store

  # The null cache store cannot count requests, so throttling is off unless a test turns it on with this store.
  config.x.rate_limiting = false
  config.x.rate_limit_store = ActiveSupport::Cache::MemoryStore.new

  config.action_dispatch.show_exceptions = :rescuable
  config.action_controller.allow_forgery_protection = false

  config.active_storage.service = :test

  config.action_mailer.perform_caching = false
  config.action_mailer.delivery_method = :test
  config.action_mailer.default_url_options = { host: "www.example.com" }

  config.active_support.deprecation = :stderr
  config.action_controller.raise_on_missing_callback_actions = true

  # A missing text is an error, so that a test finds it. Otherwise the page shows a guess made from the key.
  config.i18n.raise_on_missing_translations = true
end
