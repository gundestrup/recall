# frozen_string_literal: true

require "test_helper"

class TurnstileTest < ActionDispatch::IntegrationTest
  include SwapMethodHelper

  NEW_USER = { email: "new@example.com", name: "Nina", title: "stud.med", password: "password1234", password_confirmation: "password1234" }.freeze

  test "without keys there is no widget and sign-up works as before" do
    get new_user_registration_path
    assert_select ".cf-turnstile", count: 0
    assert_select "script[src*='challenges.cloudflare.com']", count: 0

    assert_difference("User.count", 1) { post user_registration_path, params: { user: NEW_USER } }
  end

  test "with keys the form has the widget and the privacy page tells about it" do
    with_keys do
      get new_user_registration_path
      assert_select "form[data-turbo='false'] .cf-turnstile[data-sitekey='site-key'][data-action='signup']"
      assert_select "head script[src='#{Turnstile::SCRIPT_URL}']"
      assert_select "head meta[name='turbo-visit-control'][content='reload']"

      get privacy_info_index_path
      assert_select "li", text: /Turnstile/
    end
  end

  test "only the sign-up page may load from Cloudflare" do
    with_keys do
      get new_user_registration_path
      assert_includes policy, Turnstile::ORIGIN
      assert_match(/script-src 'self' 'sha256-[^;]+ #{Turnstile::ORIGIN}/, policy)

      get new_user_session_path
      assert_not_includes policy, Turnstile::ORIGIN
    end
  end

  test "an account is only made when Cloudflare accepts the token" do
    sent = nil
    answer = { "success" => false }
    with_keys do
      swap_method(Turnstile, :verify, ->(fields) { (sent = fields) && answer }) do
        assert_no_difference("User.count") { post user_registration_path, params: { user: NEW_USER } }
        assert_nil sent, "an empty token is refused without asking"

        assert_no_difference("User.count") { post user_registration_path, params: { user: NEW_USER, "cf-turnstile-response": "bad" } }
        assert_redirected_to new_user_registration_path

        answer = { "success" => true }
        assert_difference("User.count", 1) { post user_registration_path, params: { user: NEW_USER, "cf-turnstile-response": "good" } }
        assert_equal [ "secret-key", "good", "127.0.0.1" ], sent.values_at(:secret, :response, :remoteip)
      end
    end
  end

  test "on the live site the token must come from the sign-up form on the site's own name" do
    Rails.application.config.x.turnstile_hostnames = [ "recall.example", ".school.example" ]
    with_keys do
      {
        { "action" => "signup", "hostname" => "recall.example" } => true,
        { "action" => "signup", "hostname" => "www.school.example" } => true,
        { "action" => "signup", "hostname" => "elsewhere.example" } => false,
        { "action" => "other", "hostname" => "recall.example" } => false,
        {} => false,
      }.each do |answer, expected|
        swap_method(Turnstile, :verify, ->(_) { answer.merge("success" => true) }) do
          assert_equal expected, Turnstile.passed?("token", "127.0.0.1"), answer.inspect
        end
      end
    end
  ensure
    Rails.application.config.x.turnstile_hostnames = nil
  end

  test "nobody gets in while Cloudflare cannot be reached" do
    with_keys do
      swap_method(Turnstile, :verify, ->(_) { raise Timeout::Error }) do
        assert_not Turnstile.passed?("token", "127.0.0.1")
      end
    end
  end

  private

  def policy
    response.headers["Content-Security-Policy-Report-Only"] || response.headers["Content-Security-Policy"]
  end

  def with_keys
    before = ENV.to_h.slice("TURNSTILE_SITE_KEY", "TURNSTILE_SECRET_KEY")
    ENV["TURNSTILE_SITE_KEY"] = "site-key"
    ENV["TURNSTILE_SECRET_KEY"] = "secret-key"
    yield
  ensure
    %w[TURNSTILE_SITE_KEY TURNSTILE_SECRET_KEY].each { |name| ENV[name] = before[name] }
  end
end
