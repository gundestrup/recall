# frozen_string_literal: true

require "test_helper"

class TwoFactorTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  PASSWORD = "password1234"

  setup do
    @user = User.create!(email: "two@example.com", name: "Toto", title: "stud.med", password: PASSWORD, confirmed_at: Time.current)
  end

  test "it is off until the user turns it on" do
    sign_in_with
    assert_signed_in
  end

  test "turning it on needs the password and a code from the app" do
    sign_in @user
    get two_factor_path
    assert_response :success
    assert_select "svg"
    secret = css_select("#otp-secret").text
    get two_factor_path
    assert_equal secret, css_select("#otp-secret").text, "a reload keeps the key that was scanned"

    post two_factor_path, params: { current_password: "wrong-password", otp_attempt: code }
    assert_not @user.reload.otp_required_for_login
    post two_factor_path, params: { current_password: PASSWORD, otp_attempt: "000000" }
    assert_not @user.reload.otp_required_for_login

    post two_factor_path, params: { current_password: PASSWORD, otp_attempt: code }
    assert @user.reload.otp_required_for_login
    assert_equal 8, css_select("#backup-codes").text.split.size
    raw = User.connection.select_value("SELECT otp_secret FROM users WHERE id = #{@user.id}")
    assert_not_includes raw, secret, "the key is stored encrypted"
  end

  test "signing in then needs a code, and each backup code works once" do
    backup = turn_on

    sign_in_with
    assert_not_signed_in
    sign_in_with(otp_attempt: "000000")
    assert_not_signed_in

    travel 1.minute do
      sign_in_with(otp_attempt: code)
      assert_signed_in
    end
    delete destroy_user_session_path

    sign_in_with(otp_attempt: backup.first)
    assert_signed_in
    delete destroy_user_session_path
    sign_in_with(otp_attempt: backup.first)
    assert_not_signed_in
  end

  test "an ordinary sign-in is not counted as a failed attempt" do
    sign_in_with(password: "wrong-password")
    assert_equal 1, @user.reload.failed_attempts
    sign_in_with
    assert_equal 0, @user.reload.failed_attempts
  end

  test "a password reset does not get around the code" do
    turn_on
    token = @user.send_reset_password_instructions

    put user_password_path, params: { user: { reset_password_token: token, password: "another-password", password_confirmation: "another-password" } }

    assert_redirected_to new_user_session_path
    assert_not_signed_in
  end

  test "it can be turned off with the password" do
    turn_on
    sign_in @user

    delete two_factor_path, params: { current_password: "wrong-password" }
    assert @user.reload.otp_required_for_login

    delete two_factor_path, params: { current_password: PASSWORD }
    assert_not @user.reload.otp_required_for_login
    assert_nil @user.otp_secret
  end

  test "visitors cannot open the page" do
    get two_factor_path

    assert_redirected_to new_user_session_path
  end

  private

  def code
    @user.reload.current_otp
  end

  def turn_on
    @user.update_columns(otp_required_for_login: true)
    @user.otp_secret = User.generate_otp_secret
    codes = @user.generate_otp_backup_codes!
    @user.save!(validate: false)
    codes
  end

  def sign_in_with(password: PASSWORD, **extra)
    post user_session_path, params: { user: { email: @user.email, password: password, **extra } }
  end

  def assert_signed_in
    get edit_user_registration_path
    assert_response :success
  end

  def assert_not_signed_in
    get edit_user_registration_path
    assert_redirected_to new_user_session_path
  end
end
