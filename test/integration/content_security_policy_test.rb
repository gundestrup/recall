# frozen_string_literal: true

require "test_helper"

class ContentSecurityPolicyTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  HEADER = "Content-Security-Policy-Report-Only"

  test "the policy only reports" do
    get root_path

    assert_nil response.headers["Content-Security-Policy"]
    assert_includes policy, "default-src 'self'"
    assert_includes policy, "object-src 'none'"
    assert_includes policy, "report-uri /csp-violation-reports"
  end

  test "scripts need a hash: no unsafe-inline, unsafe-eval or nonce" do
    get root_path

    script_src = policy[/script-src [^;]*/]
    assert_no_match(/unsafe|nonce|https?:/, script_src)
  end

  test "every inline script on a page is allowed by its hash, for guests and signed-in users" do
    assert_inline_scripts_allowed
    sign_in users(:two)
    assert_inline_scripts_allowed
  end

  test "a violation is logged without query strings" do
    log = capture_log do
      report "violated-directive" => "script-src-elem", "blocked-uri" => "https://evil.example/x.js?a=1",
        "document-uri" => "https://example.org/users/password/edit?reset_password_token=secret", "line-number" => 7
    end

    assert_response :no_content
    assert_includes log, '[csp] violation directive="script-src-elem" blocked="https://evil.example/x.js" ' \
      'page="https://example.org/users/password/edit" source="" line=7'
    assert_not_includes log, "secret"
  end

  test "a report cannot add its own log lines or very long values" do
    log = capture_log { report "violated-directive" => "a\n[csp] fake", "blocked-uri" => "x" * 5000 }

    assert_not_includes log, "\n[csp] fake"
    assert_not_includes log, "x" * 201
  end

  test "reports about browser extensions are not logged" do
    log = capture_log { report "violated-directive" => "script-src", "source-file" => "chrome-extension://abc/x.js" }

    assert_not_includes log, "[csp]"
  end

  test "a malformed or oversized report is ignored" do
    [ "", "nonsense", "[]", '{"csp-report":"text"}', "\xFF", { "csp-report" => { "blocked-uri" => "x" * 20_000 } }.to_json ].each do |body|
      log = capture_log { post_report(body) }

      assert_response :no_content
      assert_not_includes log, "[csp]"
    end
  end

  test "reports have their own limit" do
    Rails.configuration.x.rate_limiting = true
    Rails.configuration.x.rate_limit_store.clear
    30.times { post_report("{}") }
    assert_response :no_content

    post_report("{}")
    assert_response :too_many_requests
    get root_path
    assert_response :success
  ensure
    Rails.configuration.x.rate_limiting = false
    Rails.configuration.x.rate_limit_store.clear
  end

  private

  def policy = response.headers[HEADER]

  def assert_inline_scripts_allowed
    get root_path
    scripts = css_select("script:not([src])")
    assert_equal 2, scripts.size
    scripts.each { |script| assert_includes policy, "'sha256-#{Digest::SHA256.base64digest(script.text)}'" }
  end

  def report(values) = post_report({ "csp-report" => values }.to_json)

  def post_report(body)
    post "/csp-violation-reports", params: body, headers: { "CONTENT_TYPE" => "application/csp-report" }
  end

  def capture_log
    output = StringIO.new
    previous = ActionController::Base.logger
    ActionController::Base.logger = Logger.new(output)
    yield
    output.string
  ensure
    ActionController::Base.logger = previous
  end
end
