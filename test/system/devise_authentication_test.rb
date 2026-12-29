require "application_system_test_case"

# The parts of signing in that go through an email or a cookie. The forms themselves are in auth_flow_test.rb.
class DeviseAuthenticationTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper

  NEW_PASSWORD = "another-long-secret-456".freeze

  setup do
    @user = users(:two)
    ActionMailer::Base.deliveries.clear
  end

  test "a new user signs in after following the link in the confirmation email" do
    user = User.create!(email: "new.student@example.com", name: "New Student", title: "Student",
                        password: PASSWORD, password_confirmation: PASSWORD)
    ui_sign_in(user, wait: false)
    assert_text(/confirm your email/i)
    assert_no_button "Sign out"

    visit link_in_email_to(user)
    assert_text(/successfully confirmed/i)
    ui_sign_in(user)
    assert_text "New Student"
  end

  test "a forgotten password is replaced through the link in the email" do
    visit new_user_password_path
    fill_in "Email", with: @user.email
    find("main form button[type=submit]").click
    assert_text(/instructions/i)

    visit link_in_email_to(@user)
    fill_in "New password", with: NEW_PASSWORD
    fill_in "Confirm new password", with: NEW_PASSWORD
    find("main form button[type=submit]").click
    assert_button "Sign out"

    ui_sign_out
    ui_sign_in(@user, password: NEW_PASSWORD)
  end

  test "remember me keeps the user signed in when the session is gone" do
    visit new_user_session_path
    fill_in "Email", with: @user.email
    fill_in "Password", with: PASSWORD
    check "Remember me"
    find("main form button[type=submit]").click
    assert_button "Sign out"

    page.driver.browser.manage.delete_cookie(Rails.application.config.session_options[:key])
    visit root_path

    assert_button "Sign out"
  end

  test "too many wrong passwords lock the account until the link in the email is followed" do
    @user.update_columns(failed_attempts: Devise.maximum_attempts)
    ui_sign_in(@user, password: "wrong-password", wait: false)
    assert_text(/invalid/i)
    assert @user.reload.access_locked?

    ui_sign_in(@user, wait: false)
    assert_text(/invalid/i)
    assert_no_button "Sign out"

    visit link_in_email_to(@user)
    assert_text(/unlocked/i)
    ui_sign_in(@user)
  end

  private

  # The path of the link, because the address in the email belongs to the real site.
  def link_in_email_to(user)
    # The request only queues the email, so run the queue until it is there.
    Timeout.timeout(Capybara.default_max_wait_time) do
      until ActionMailer::Base.deliveries.any? { |mail| mail.to == [ user.email ] }
        perform_enqueued_jobs
        sleep 0.1
      end
    end
    mail = ActionMailer::Base.deliveries.reverse.find { |delivery| delivery.to == [ user.email ] }
    URI(Nokogiri::HTML(mail.body.decoded).at_css("a[href*=token]")["href"]).request_uri
  end
end
