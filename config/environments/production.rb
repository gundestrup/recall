# frozen_string_literal: true

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false

  # Rails serves the compiled CSS and JavaScript itself: the reverse proxy in front only forwards. File names
  # carry a digest, so browsers may keep them for a year.
  config.public_file_server.enabled = true
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }
  config.active_storage.service = :local

  config.force_ssl = ENV["FORCE_SSL"] == "true"
  config.assume_ssl = true

  # Answer only to the names the site is served under, behind the proxy. The
  # health check may use any name. Without APP_HOST every name is accepted.
  if ENV["APP_HOST"].present?
    config.hosts = [ ENV["APP_HOST"], *ENV["ALLOWED_HOSTS"].to_s.split(",") ].map(&:strip).compact_blank
    config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
    # A Turnstile token is only accepted when it was made on one of the same names.
    config.x.turnstile_hostnames = config.hosts
  end

  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.log_tags = [:request_id]
  config.logger = ActiveSupport::TaggedLogging.logger(STDOUT) if ENV["RAILS_LOG_TO_STDOUT"].present?

  # Fragment caches, cached statistics and rate-limit counters live in the SQLite cache database.
  config.action_controller.perform_caching = true
  config.cache_store = :solid_cache_store
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  config.action_mailer.perform_caching = false
  config.action_mailer.raise_delivery_errors = true

  # Links in mails, and the SMTP server. docker-compose passes unset variables as empty strings, hence presence.
  app_host = ENV["APP_HOST"].presence || "irecall.dk"
  config.action_mailer.default_url_options = { host: app_host, protocol: ENV["APP_PROTOCOL"].presence || "https" }

  smtp_port = (ENV["SMTP_PORT"].presence || 587).to_i
  smtp_user = ENV.fetch("SMTP_USERNAME", nil).presence
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.smtp_settings = {
    address: ENV["SMTP_ADDRESS"].presence || "localhost",
    port: smtp_port,
    domain: ENV["SMTP_DOMAIN"].presence || app_host,
    user_name: smtp_user,
    password: ENV.fetch("SMTP_PASSWORD", nil).presence,
    authentication: (:plain if smtp_user),
    # Port 465 is encrypted from the start. Elsewhere, never send a password without STARTTLS.
    tls: (true if smtp_port == 465),
    enable_starttls: (true if smtp_user && smtp_port != 465),
    open_timeout: 5,
    read_timeout: 5,
  }.compact

  config.i18n.fallbacks = true
  config.active_support.report_deprecations = false
  config.active_record.dump_schema_after_migration = false
end
