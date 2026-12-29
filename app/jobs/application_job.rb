# Base class for all application jobs
# Provides common job functionality including error handling and retry logic
class ApplicationJob < ActiveJob::Base
  # The queue is a separate database, so without this a job could start before
  # the data it needs is committed, or run after a rollback.
  self.enqueue_after_transaction_commit = true

  # Retry on common transient errors
  # Rails 8.1 supports :polynomially_longer as the backoff strategy.
  retry_on ActiveRecord::Deadlocked, wait: :polynomially_longer, attempts: 3
  retry_on ActiveRecord::ConnectionTimeoutError, wait: 5.seconds, attempts: 2
  retry_on Timeout::Error, wait: :polynomially_longer, attempts: 3

  # Discard jobs that can't be recovered
  discard_on ActiveJob::DeserializationError
  discard_on ActiveRecord::RecordNotFound

  # Set default queue
  queue_as :default

  # Add performance monitoring
  around_perform do |job, block|
    start_time = Time.current
    job_name = job.class.name

    Rails.logger.info "[Job] Starting #{job_name} with arguments: #{job.arguments}"

    begin
      result = block.call
      duration = Time.current - start_time

      # Log slow jobs
      if duration > 30.seconds
        Rails.logger.warn "[Job] Slow job detected: #{job_name} took #{duration.round(2)}s"
      end

      Rails.logger.info "[Job] Completed #{job_name} in #{duration.round(2)}s"
      result
    rescue => e
      duration = Time.current - start_time
      Rails.logger.error "[Job] Failed #{job_name} after #{duration.round(2)}s: #{e.message}"
      raise
    end
  end
end
