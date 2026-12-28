# frozen_string_literal: true

require "test_helper"
require_relative "../support/production_boot_helper"

# The test environment has its own mail host and delivery method, so these tests boot production.
class ProductionMailTest < ActiveSupport::TestCase
  include ProductionBootHelper

  SCRIPT = <<~RUBY
    mail = ActionMailer::Base
    link = Rails.application.routes.url_helpers.user_confirmation_url(confirmation_token: "abc", **mail.default_url_options)
    puts "RESULT " + { link: link, smtp: mail.smtp_settings, delivery: mail.delivery_method,
                       sender: Devise.mailer_sender, from: ApplicationMailer.default[:from] }.to_json
  RUBY

  test "links and SMTP follow the environment variables" do
    result = boot_production(
      SCRIPT,
      "APP_HOST" => "cards.test", "APP_PROTOCOL" => "https", "DEFAULT_FROM_EMAIL" => "hello@cards.test",
      "SMTP_ADDRESS" => "smtp.cards.test", "SMTP_PORT" => "2525", "SMTP_DOMAIN" => "cards.test",
      "SMTP_USERNAME" => "mailer", "SMTP_PASSWORD" => "test-only"
    )

    assert_equal "https://cards.test/users/confirmation?confirmation_token=abc", result["link"]
    assert_equal "smtp", result["delivery"]
    assert_equal "hello@cards.test", result["sender"]
    assert_equal "hello@cards.test", result["from"]

    smtp = result["smtp"]
    assert_equal [ "smtp.cards.test", 2525, "cards.test" ], smtp.values_at("address", "port", "domain")
    assert_equal [ "mailer", "test-only", "plain" ], smtp.values_at("user_name", "password", "authentication")
    assert smtp["enable_starttls"], "a password must not be sent over an unencrypted connection"
  end

  # docker-compose passes variables that are not set as empty strings.
  test "blank variables fall back to working defaults" do
    result = boot_production(
      SCRIPT,
      %w[APP_HOST APP_PROTOCOL DEFAULT_FROM_EMAIL SMTP_ADDRESS SMTP_PORT SMTP_DOMAIN SMTP_USERNAME SMTP_PASSWORD].index_with("")
    )

    assert_equal "https://irecall.dk/users/confirmation?confirmation_token=abc", result["link"]
    assert_equal "no-reply@irecall.dk", result["sender"]
    assert_equal [ "localhost", 587, "irecall.dk" ], result["smtp"].values_at("address", "port", "domain")
    assert_nil result["smtp"]["authentication"]
  end
end
