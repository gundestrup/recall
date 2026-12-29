# frozen_string_literal: true

require "test_helper"
require "open3"

class ErrorDashboardTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "only admins reach the recorded errors" do
    get "/admin/errors"
    assert_response :forbidden

    sign_in users(:two)
    get "/admin/errors"
    assert_response :forbidden

    sign_in users(:one)
    get "/admin/errors"
    assert_response :success
  end

  test "the gem's password login is not a way in" do
    get "/admin/errors", headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("gandalf", "youshallnotpass") }

    assert_response :forbidden
  end

  test "the webhook address takes nothing" do
    post "/admin/errors/webhooks/github", params: {}

    assert_not_includes 200..299, response.status
  end

  test "an error is recorded without secrets, in its own database" do
    assert_difference("RailsErrorDashboard::ErrorLog.count", 1) do
      Rails.error.report(RuntimeError.new("boom"), handled: false,
                         context: { params: { password: "hunter2-secret", email: "someone@example.com" }, user_id: users(:two).id })
    end

    stored = RailsErrorDashboard::ErrorLog.order(:id).last.attributes.values.join(" ")
    assert_no_match(/hunter2-secret|someone@example\.com/, stored)
    assert_not_equal ActiveRecord::Base.connection_db_config.database, RailsErrorDashboard::ErrorLog.connection_db_config.database
  end

  test "a page that fails is recorded with the version of the app, and the Releases page shows it" do
    swap_method(SearchService, :new, ->(*, **) { raise "search is broken" }) do
      assert_raises(RuntimeError) { get search_index_path(search: "heart") }
    end

    stored = RailsErrorDashboard::ErrorLog.order(:id).last
    assert_equal "search is broken", stored.message
    assert_equal AppVersion.new.to_s, stored.app_version

    sign_in users(:one)
    get "/admin/errors/errors/releases"
    assert_response :success
    assert_select "body", text: /#{Regexp.escape(AppVersion.new.to_s)}/
    assert_no_match(/No version data/i, response.body)
  end

  test "the commit that Kamal deployed is recorded with an error" do
    output, status = Open3.capture2e({ "KAMAL_VERSION" => "abc123" }, "bin/rails", "runner",
                                     "puts RailsErrorDashboard::Commands::LogError.capture_git_sha", chdir: Rails.root.to_s)

    assert_predicate status, :success?, output
    assert_equal "abc123", output.lines(chomp: true).find { it.match?(/\A\h+\z/) }, output
  end

  test "an email address inside the text of an error is not stored" do
    cause = RuntimeError.new("550 5.1.1 <someone@example.com> user unknown")
    error = begin
      begin
        raise cause
      rescue RuntimeError
        raise ArgumentError, "Could not write to someone@example.com"
      end
    rescue ArgumentError => e
      e
    end
    Rails.error.report(error, handled: false, context: { request_url: "/search?q=someone%40example.com" })

    stored = RailsErrorDashboard::ErrorLog.order(:id).last
    assert_equal "Could not write to [FILTERED]", stored.message
    assert_no_match(/someone/, stored.attributes.values.join(" "))
  end

  test "the cause of an error stays readable when an email address is taken out of it" do
    error = assert_raises(RuntimeError) do
      raise IOError, "550 <søren.b+x@mail.example.com> user unknown"
    rescue IOError
      raise "The email was not sent"
    end

    Rails.error.report(error, handled: false)

    stored = RailsErrorDashboard::ErrorLog.order(:id).last
    assert_equal "550 <[FILTERED]> user unknown", JSON.parse(stored.exception_cause).sole["message"]
  end

  test "an error that has not happened for 30 days is deleted" do
    Rails.error.report(RuntimeError.new("old"), handled: false)
    old = RailsErrorDashboard::ErrorLog.order(:id).last
    Rails.error.report(ArgumentError.new("new"), handled: false)
    old.update_columns(occurred_at: 31.days.ago, last_seen_at: 31.days.ago)

    RailsErrorDashboard::RetentionCleanupJob.perform_now

    assert_not RailsErrorDashboard::ErrorLog.exists?(old.id)
    assert_equal [ "new" ], RailsErrorDashboard::ErrorLog.where(error_type: "ArgumentError").pluck(:message)
  end

  test "only the dashboard may load from other sites, and its scripts need a nonce" do
    sign_in users(:one)
    get "/admin/errors"
    policy = response.headers["Content-Security-Policy-Report-Only"]
    assert_match(/script-src 'self' https:\/\/cdn\.jsdelivr\.net 'nonce-/, policy)
    assert_no_match(/script-src[^;]*unsafe/, policy)
    assert_select "script:not([src]):not([nonce])", count: 0

    get admin_root_path
    assert_not_includes response.headers["Content-Security-Policy-Report-Only"], "jsdelivr"
  end

  test "the privacy page tells about it" do
    get privacy_info_index_path

    assert_select "li", text: /30 days/
  end
end
