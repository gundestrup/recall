require "test_helper"
require_relative "support/system_test_helper"

# Capybara 3.40 ends every reset with Storage.clearDataForOrigin(origin: "*"), which current
# Chrome rejects ("* is not a valid URL"). Clear cookies with Network.clearBrowserCookies
# instead so sessions do not leak between tests. Remove once Capybara ships a fix.
module ChromeResetCompat
  def execute_cdp(cmd, params = {})
    return super("Network.clearBrowserCookies") if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetCompat) if defined?(Capybara::Selenium::Driver::ChromeDriver)

# While a page is being replaced, Chrome can report a vanished element as an "unknown error". Capybara only
# retries the errors it knows, so let it treat this one like any other stale element.
module ChromeStaleNodeCompat
  def catch_error?(error, errors = nil)
    super || error.message.include?("Node with given id does not belong to the document")
  end
end
Capybara::Node::Base.prepend(ChromeStaleNodeCompat)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Use headless chrome for speed
  #
  # Chrome looks up typed passwords in a list of leaked ones. The test password is on it, and the warning that
  # follows about a second later takes every key press and click away from the page.
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ] do |options|
    options.add_preference("profile.password_manager_leak_detection", false)
    options.add_preference("credentials_enable_service", false)
  end

  # How long an assertion waits for the page to catch up. The default of 2 seconds is too short when the
  # machine is busy. A test that passes does not get slower: waiting ends as soon as the page is right.
  Capybara.default_max_wait_time = 15

  # Ensure Puma handles requests properly
  Capybara.server = :puma, { Silent: true }

  include Devise::Test::IntegrationHelpers

  # Turbo's helper waits for every <turbo-cable-stream-source> to connect after each visit.
  # ApplicationCable::Connection rejects guests, so on public pages that wait can never finish.
  # Broadcast delivery is covered by the channel/model tests, not by these browser tests.
  def connect_turbo_cable_stream_sources; end

  # login_as registers a Warden hook that would otherwise sign the next test in automatically.
  teardown { Warden.test_reset! }

  # Capybara clears the cookies first and only then waits for requests that are still running, so a late
  # response could sign the next test in as this test's user. Clear them again when all is quiet.
  def after_teardown
    super
  ensure
    driver = Capybara.current_session.driver
    driver.browser.execute_cdp("Network.clearBrowserCookies") if driver.instance_variable_get(:@browser)
  end

  include SystemTestHelper
  include UiTestHelper
  include ApplicationHelper

  # Use fixtures for system tests (same as unit tests)
  # Fixtures are loaded automatically by test_helper.rb
end
