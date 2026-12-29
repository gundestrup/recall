# frozen_string_literal: true

Rails.application.configure do
  config.enable_reloading = true
  config.eager_load = false
  config.consider_all_requests_local = true
  config.server_timing = true

  # Caching is off by default so pages always show fresh data. Run `bin/rails dev:cache` to turn
  # fragment caching and the cached statistics on (it creates tmp/caching-dev.txt) and off again.
  if Rails.root.join("tmp/caching-dev.txt").exist?
    config.action_controller.perform_caching = true
    config.action_controller.enable_fragment_cache_logging = true
  else
    config.action_controller.perform_caching = false
  end
  # A memory store either way: rate limiting counts requests in it.
  config.cache_store = :memory_store
  # Solid Queue's tables (used by the admin dashboard) live in their own file, as in production.
  config.solid_queue.connects_to = { database: { writing: :queue } }

  config.active_storage.service = :local

  config.action_mailer.raise_delivery_errors = false
  config.action_mailer.perform_caching = false
  config.action_mailer.default_url_options = { host: "localhost", port: 3000 }

  config.active_support.deprecation = :log
  config.active_support.disallowed_deprecation_warnings = []

  config.active_record.migration_error = :page_load
  config.active_record.verbose_query_logs = true
  config.active_job.verbose_enqueue_logs = true

  config.action_controller.raise_on_missing_callback_actions = true
end
