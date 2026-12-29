# frozen_string_literal: true

require "test_helper"
require_relative "../support/production_boot_helper"

# The test environment does not set config.hosts, so these tests boot production.
class ProductionHostsTest < ActiveSupport::TestCase
  include ProductionBootHelper

  SCRIPT = <<~RUBY
    req = Rack::MockRequest.new(Rails.application)
    statuses = {
      up_evil: req.get("/up", "HTTP_HOST" => "evil.test").status,
      missing_good: req.get("/missing", "HTTP_HOST" => "cards.test").status,
      missing_extra: req.get("/missing", "HTTP_HOST" => "www.cards.test").status,
      missing_evil: req.get("/missing", "HTTP_HOST" => "evil.test").status,
      health_evil: req.get("/health", "HTTP_HOST" => "evil.test").status
    }
    puts "RESULT " + statuses.to_json
  RUBY

  test "production answers only APP_HOST and ALLOWED_HOSTS, but always /up" do
    result = boot_production(
      SCRIPT,
      "APP_HOST" => "cards.test", "ALLOWED_HOSTS" => "www.cards.test", "FORCE_SSL" => "false"
    )

    assert_equal 200, result["up_evil"], "/up is excluded from the host check"
    assert_equal 404, result["missing_good"]
    assert_equal 404, result["missing_extra"]
    assert_equal 403, result["missing_evil"]
    assert_equal 403, result["health_evil"], "/health is still restricted to known hosts"
  end

  test "without APP_HOST every hostname is accepted" do
    result = boot_production(SCRIPT, "APP_HOST" => "", "ALLOWED_HOSTS" => "", "FORCE_SSL" => "false")

    assert_equal 404, result["missing_evil"]
    assert_equal 401, result["health_evil"], "no API key is configured, so /health refuses"
  end
end
