# Solid Queue configuration following official best practices
# https://github.com/rails/solid_queue

Rails.application.configure do
  # The queue connection (storage/recall_production_queue.sqlite3) is set in config/environments/production.rb.

  # Silence Active Record logs when polling (recommended)
  config.solid_queue.silence_polling = ENV.fetch("SOLID_QUEUE_SILENCE_POLLING") {
    Rails.env.production? ? "true" : "false"
  } == "true"

  # Keep finished jobs for debugging in development, clean up in production
  config.solid_queue.preserve_finished_jobs = ENV.fetch("SOLID_QUEUE_PRESERVE_FINISHED") {
    Rails.env.development? ? "true" : "false"
  } == "true"

  # How long to keep finished jobs (only if preserve_finished_jobs is true)
  config.solid_queue.clear_finished_jobs_after = ENV.fetch("SOLID_QUEUE_CLEAR_AFTER") {
    Rails.env.development? ? 7 : 1
  }.to_i.days

  # Process heartbeat and health monitoring
  config.solid_queue.process_heartbeat_interval = ENV.fetch("SOLID_QUEUE_HEARTBEAT_INTERVAL", 60).to_i.seconds
  config.solid_queue.process_alive_threshold = ENV.fetch("SOLID_QUEUE_ALIVE_THRESHOLD", 300).to_i.seconds

  # Graceful shutdown timeout
  config.solid_queue.shutdown_timeout = ENV.fetch("SOLID_QUEUE_SHUTDOWN_TIMEOUT", 5).to_i.seconds

  # Custom error handler for Solid Queue internal errors (not job errors)
  config.solid_queue.on_thread_error = ->(exception) do
    Rails.logger.error("[SolidQueue] Thread error: #{exception.class} - #{exception.message}")
    Rails.error.report(exception, handled: false)
  end
end
