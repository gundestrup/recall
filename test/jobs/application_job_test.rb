require "test_helper"

class ApplicationJobTest < ActiveJob::TestCase
  class NoopJob < ApplicationJob
    def perform(value)
      value
    end
  end

  class DeadlockingJob < ApplicationJob
    def perform
      raise ActiveRecord::Deadlocked
    end
  end

  class MissingRecordJob < ApplicationJob
    def perform
      raise ActiveRecord::RecordNotFound
    end
  end

  class RaisingJob < ApplicationJob
    def perform
      raise StandardError, "boom"
    end
  end

  test "is an ActiveJob using the default queue" do
    assert_kind_of ActiveJob::Base, ApplicationJob.new
    assert_equal "default", ApplicationJob.new.queue_name
  end

  test "enqueues jobs on the default queue" do
    assert_enqueued_with(job: NoopJob, queue: "default", args: [ "value" ]) do
      NoopJob.perform_later("value")
    end
  end

  test "waits for the transaction to commit before enqueueing" do
    assert_enqueued_jobs 1, only: NoopJob do
      ActiveRecord::Base.transaction do
        NoopJob.perform_later("value")
        assert_no_enqueued_jobs only: NoopJob
      end
    end
  end

  test "drops a job enqueued in a transaction that rolls back" do
    assert_no_enqueued_jobs only: NoopJob do
      ActiveRecord::Base.transaction do
        NoopJob.perform_later("value")
        raise ActiveRecord::Rollback
      end
    end
  end

  test "configures retries for transient database and timeout errors" do
    handlers = ApplicationJob.rescue_handlers.map(&:first)

    assert_equal [
      "ActiveRecord::Deadlocked",
      "ActiveRecord::ConnectionTimeoutError",
      "Timeout::Error",
    ], handlers.first(3)
  end

  test "configures discard behavior for deserialization and missing-record errors" do
    handlers = ApplicationJob.rescue_handlers.map(&:first)

    assert_equal [
      "ActiveJob::DeserializationError",
      "ActiveRecord::RecordNotFound",
    ], handlers.last(2)
  end

  test "retries a concrete job that raises a deadlock" do
    assert_enqueued_jobs 1, only: DeadlockingJob do
      assert_nothing_raised { DeadlockingJob.perform_now }
    end
  end

  test "discards a concrete job that raises RecordNotFound" do
    assert_no_enqueued_jobs(only: MissingRecordJob) do
      assert_nothing_raised { MissingRecordJob.perform_now }
    end
  end

  test "performs a concrete job successfully" do
    assert_equal "value", NoopJob.perform_now("value")
  end

  test "around_perform re-raises failures" do
    assert_raises(StandardError) do
      RaisingJob.perform_now
    end
  end
end
