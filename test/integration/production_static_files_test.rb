# frozen_string_literal: true

require "test_helper"
require_relative "../support/production_boot_helper"

# The reverse proxy only forwards requests, so Rails itself must serve the compiled CSS and JavaScript in public/.
class ProductionStaticFilesTest < ActiveSupport::TestCase
  include ProductionBootHelper

  SCRIPT = <<~RUBY
    status, headers, = Rails.application.call(Rack::MockRequest.env_for("https://irecall.dk/icon.svg"))
    puts "RESULT " + { status: status, type: headers["content-type"], cache: headers["cache-control"] }.to_json
  RUBY

  test "production serves files in public with a long cache time, without any variable set" do
    result = boot_production(SCRIPT, "RAILS_SERVE_STATIC_FILES" => nil)

    assert_equal 200, result["status"]
    assert_equal "image/svg+xml", result["type"]
    assert_equal "public, max-age=#{1.year.to_i}", result["cache"]
  end
end
