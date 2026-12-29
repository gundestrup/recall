# frozen_string_literal: true

require "test_helper"

class RateLimitingTest < ActionDispatch::IntegrationTest
  setup do
    @store = Rails.configuration.x.rate_limit_store
    @store.clear
    Rails.configuration.x.rate_limiting = true
  end

  teardown do
    Rails.configuration.x.rate_limiting = false
    @store.clear
  end

  test "sign-in attempts from one address are limited to 5 per 20 seconds" do
    5.times do
      post user_session_path, params: { user: { email: "someone@example.com", password: "wrong" } }
      assert_not_equal 429, response.status
    end

    post user_session_path, params: { user: { email: "someone@example.com", password: "wrong" } }

    assert_response :too_many_requests
    assert_equal "20", response.headers["Retry-After"]
    assert_includes response.body, "Too Many Requests"
  end

  test "sign-in attempts against one account are limited across different addresses" do
    5.times do |index|
      post user_session_path, params: { user: { email: "Target@Example.com", password: "wrong" } },
        env: { "REMOTE_ADDR" => "10.0.0.#{index + 1}" }
      assert_not_equal 429, response.status
    end

    post user_session_path, params: { user: { email: " target@example.com ", password: "wrong" } },
      env: { "REMOTE_ADDR" => "10.0.0.99" }

    assert_response :too_many_requests
  end

  test "a malformed user parameter does not break throttling" do
    post user_session_path, params: { user: "not-a-hash" }

    assert_not_equal 500, response.status
  end

  test "different accounts from different addresses are not affected" do
    6.times do |index|
      post user_session_path, params: { user: { email: "person#{index}@example.com", password: "wrong" } },
        env: { "REMOTE_ADDR" => "10.0.1.#{index + 1}" }
      assert_not_equal 429, response.status
    end
  end

  test "password reset requests are limited to 3 per hour per address" do
    3.times do
      post user_password_path, params: { user: { email: "someone@example.com" } }
      assert_not_equal 429, response.status
    end

    post user_password_path, params: { user: { email: "someone@example.com" } }

    assert_response :too_many_requests
    assert_equal "3600", response.headers["Retry-After"]
  end

  test "confirmation and unlock emails are limited to 3 requests per hour per address" do
    [ user_confirmation_path, user_unlock_path ].each do |path|
      3.times do
        post path, params: { user: { email: "someone@example.com" } }
        assert_not_equal 429, response.status, path
      end

      post path, params: { user: { email: "someone@example.com" } }

      assert_response :too_many_requests, path
    end
  end

  test "emails to reset, confirm or unlock are limited to 100 per day from all addresses together" do
    [ user_password_path, user_confirmation_path, user_unlock_path ].each do |path|
      100.times do |index|
        post path, params: { user: { email: "someone@example.com" } }, env: { "REMOTE_ADDR" => "10.0.3.#{index + 1}" }
        assert_not_equal 429, response.status, path
      end

      post path, params: { user: { email: "someone@example.com" } }, env: { "REMOTE_ADDR" => "10.0.3.200" }

      assert_response :too_many_requests, path
    end
  end

  test "sign-ups are limited to 5 per hour per address" do
    5.times do |index|
      post user_registration_path, params: { user: { email: "new#{index}@example.com", password: "x" } }
      assert_not_equal 429, response.status
    end

    post user_registration_path, params: { user: { email: "new6@example.com", password: "x" } }

    assert_response :too_many_requests
  end

  test "sign-ups from all addresses together are limited to 100 per day" do
    100.times do |index|
      post user_registration_path, params: { user: { email: "new#{index}@example.com", password: "x" } },
        env: { "REMOTE_ADDR" => "10.0.2.#{index + 1}" }
      assert_not_equal 429, response.status
    end

    post user_registration_path, params: { user: { email: "last@example.com", password: "x" } },
      env: { "REMOTE_ADDR" => "10.0.2.200" }

    assert_response :too_many_requests
    assert_equal "86400", response.headers["Retry-After"]
  end

  test "all requests from one address are limited to 300 per 5 minutes" do
    300.times { get health_check_path }
    assert_response :success

    get health_check_path

    assert_response :too_many_requests
    assert_equal "300", response.headers["Retry-After"]
  end

  test "nothing is throttled while throttling is switched off" do
    Rails.configuration.x.rate_limiting = false

    7.times do
      post user_session_path, params: { user: { email: "someone@example.com", password: "wrong" } }
      assert_not_equal 429, response.status
    end
  end
end
