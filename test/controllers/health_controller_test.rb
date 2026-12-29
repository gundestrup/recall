require "test_helper"

class HealthControllerTest < ActionDispatch::IntegrationTest
  test "reports a healthy database, cache, and queue through the public endpoint" do
    get health_check_path, headers: { "ACCEPT" => "application/json" }

    assert_response :success
    health = response.parsed_body
    assert_equal "ok", health["status"]
    assert_equal "connected", health.dig("database", "status")
    assert_equal "connected", health.dig("cache", "status")
    assert_equal "configured", health.dig("background_jobs", "status")
    assert_match(/\A\d{4}-\d{2}-\d{2}T/, health["timestamp"])
    assert_equal Rails.env.to_s, health.dig("version", "environment")
    assert_kind_of Integer, health.dig("uptime", "seconds")
  end

  test "returns a JSON health document when requested by an HTML client" do
    get health_check_path, headers: { "ACCEPT" => "text/html" }

    assert_response :success
    assert_equal "application/json", response.media_type
    assert_equal "application/json", response.headers["Content-Type"].split(";").first
    assert_equal "ok", response.parsed_body["status"]
  end

  test "a database that cannot be queried is reported as an error with status 503" do
    with_singleton_method(ActiveRecord::Base, :with_connection, ->(*) { raise "no database" }) do
      get health_check_path
    end

    assert_response :service_unavailable
    assert_equal "error", response.parsed_body.dig("database", "status")
    assert_equal "error", response.parsed_body["status"]
  end

  # In production a request often gets a connection that has not been used yet. active? is false for it.
  test "a connection that is not open yet does not count as a broken database" do
    with_singleton_method(ActiveRecord::Base.connection, :active?, -> { false }) do
      get health_check_path
    end

    assert_response :success
    assert_equal "connected", response.parsed_body.dig("database", "status")
  end

  test "a failing cache is reported as an error with status 503" do
    with_singleton_method(Rails.cache, :write, ->(*_args) { raise "cache unavailable" }) do
      get health_check_path
    end

    assert_response :service_unavailable
    assert_equal "error", response.parsed_body["status"]
    assert_equal "error", response.parsed_body.dig("cache", "status")
    assert_equal "cache unavailable", response.parsed_body.dig("cache", "error")
  end

  test "reports an unavailable queue in the endpoint response" do
    original = SolidQueue if defined?(SolidQueue)
    Object.send(:remove_const, :SolidQueue) if defined?(SolidQueue)

    get health_check_path

    assert_response :success
    assert_equal "not_configured", response.parsed_body.dig("background_jobs", "status")
  ensure
    Object.const_set(:SolidQueue, original) if original
  end

  test "is publicly accessible in the test environment" do
    get health_check_path

    assert_response :success
    assert_nil response.parsed_body["error"]
  end

  test "requires and accepts the monitor key in production" do
    ENV["HEALTH_CHECK_API_KEY"] = "monitor-secret"

    in_production do
      get health_check_path
      assert_response :unauthorized
      assert_equal "unauthorized", response.parsed_body["status"]
      assert_equal "Invalid API key", response.parsed_body["error"]

      get health_check_path, headers: { "X-API-Key" => "wrong" }
      assert_response :unauthorized

      get health_check_path, headers: { "X-API-Key" => "monitor-secret" }
      assert_response :success
      assert_equal "ok", response.parsed_body["status"]
    end
  ensure
    ENV.delete("HEALTH_CHECK_API_KEY")
  end

  test "stays closed in production when no monitor key is configured" do
    [ nil, "" ].each do |configured|
      ENV["HEALTH_CHECK_API_KEY"] = configured

      in_production do
        get health_check_path
        assert_response :unauthorized

        get health_check_path, headers: { "X-API-Key" => "" }
        assert_response :unauthorized
      end
    end
  ensure
    ENV.delete("HEALTH_CHECK_API_KEY")
  end

  test "returns service unavailable when building the answer raises" do
    original = HealthController.instance_method(:calculate_uptime)
    HealthController.define_method(:calculate_uptime) { raise "health failure" }

    get health_check_path

    assert_response :service_unavailable
    assert_equal "error", response.parsed_body["status"]
    assert_equal "health failure", response.parsed_body["error"]
  ensure
    HealthController.define_method(:calculate_uptime, original)
    HealthController.send(:private, :calculate_uptime)
  end

  test "uptime counts from the start of the process" do
    booted_at = HealthController::BOOTED_AT
    replace_booted_at(Process.clock_gettime(Process::CLOCK_MONOTONIC) - 7200)

    get health_check_path

    assert_in_delta 7200, response.parsed_body.dig("uptime", "seconds"), 5
  ensure
    replace_booted_at(booted_at)
  end

  private

  def replace_booted_at(value)
    HealthController.send(:remove_const, :BOOTED_AT)
    HealthController.const_set(:BOOTED_AT, value)
  end

  def in_production(&block)
    production_environment = ActiveSupport::StringInquirer.new("production")
    with_singleton_method(Rails, :env, -> { production_environment }, &block)
  end

  def with_singleton_method(object, name, replacement)
    original = object.method(name)
    object.define_singleton_method(name, &replacement)
    yield
  ensure
    object.define_singleton_method(name, original)
  end
end
