# Health check controller for production monitoring
class HealthController < ApplicationController
  # This file is loaded at boot in production.
  BOOTED_AT = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  WORKING = %w[connected configured not_configured].freeze

  skip_before_action :verify_authenticity_token

  # Add authentication for production environments
  before_action :authenticate_monitor!, if: -> { Rails.env.production? }

  # Answers 503 when a check fails, so a monitor that only looks at the status code notices.
  def show
    health = health_status
    render json: health, status: health[:status] == "ok" ? :ok : :service_unavailable
  rescue => e
    render json: {
      status: "error",
      error: e.message,
      timestamp: Time.now.iso8601,
    }, status: :service_unavailable
  end

  private

  def health_status
    checks = {
      database: check_database,
      cache: check_cache,
      storage: check_storage,
      background_jobs: check_background_jobs,
    }

    {
      status: checks.values.all? { |check| WORKING.include?(check[:status]) } ? "ok" : "error",
      timestamp: Time.now.iso8601,
      version: {
        ruby: RUBY_VERSION,
        rails: Rails::VERSION::STRING,
        environment: Rails.env,
      },
      **checks,
      uptime: calculate_uptime,
    }
  end

  # A query, because connection.active? is false for a connection that has not been used yet.
  def check_database
    ActiveRecord::Base.with_connection { |connection| connection.select_value("SELECT 1") }
    { status: "connected" }
  rescue => e
    { status: "error", error: e.message }
  end

  def check_cache
    # Test Solid Cache (database-backed caching) round-trip
    token = Time.now.to_i
    Rails.cache.write("health_check", token)
    read_back = Rails.cache.read("health_check")
    Rails.cache.delete("health_check")

    if read_back == token
      { status: "connected", type: Rails.cache.class.name }
    else
      { status: "error", error: "Cache read returned #{read_back.inspect}, expected #{token}" }
    end
  rescue => e
    { status: "error", error: e.message }
  end

  def check_storage
    service = ActiveStorage::Blob.service
    if service
      { status: "configured", service: service.class.name }
    else
      { status: "not_configured" }
    end
  rescue => e
    { status: "error", error: e.message }
  end

  def check_background_jobs
    begin
      # Check Solid Queue if available
      if defined?(SolidQueue)
        { status: "configured", version: SolidQueue::VERSION }
      else
        { status: "not_configured" }
      end
    rescue => e
      { status: "error", error: e.message }
    end
  end

  def calculate_uptime
    uptime_seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - BOOTED_AT
    uptime_hours = uptime_seconds / 3600
    uptime_days = uptime_hours / 24

    {
      seconds: uptime_seconds.to_i,
      human_readable: "#{uptime_days.round(1)} days, #{(uptime_hours % 24).round(1)} hours",
    }
  end

  def authenticate_monitor!
    api_key = request.headers["X-API-Key"].to_s
    expected_key = ENV["HEALTH_CHECK_API_KEY"]

    # With no key configured, nobody gets in.
    unless expected_key.present? && ActiveSupport::SecurityUtils.secure_compare(api_key, expected_key)
      render json: {
        status: "unauthorized",
        error: "Invalid API key",
      }, status: :unauthorized
    end
  end
end
