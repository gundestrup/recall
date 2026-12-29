# frozen_string_literal: true

require "test_helper"

# The accounts from the old site are confirmed but have no password. Their owners choose one themselves.
class OldAccountsTest < ActionDispatch::IntegrationTest
  NEW_PASSWORD = "a-brand-new-password"

  setup do
    @user = users(:two)
    @user.update_columns(encrypted_password: "", locale: nil)
    ActionMailer::Base.deliveries.clear
  end

  test "nobody can sign in to an account without a password" do
    [ "", " ", "password1234" ].each do |password|
      post user_session_path, params: { user: { email: @user.email, password: password } }

      assert_response :unprocessable_content
      get edit_user_registration_path
      assert_redirected_to new_user_session_path
    end
  end

  test "the sign-in page tells what to do, in both languages" do
    { en: "Did you have an account on the old ReCALL site?", da: "Havde du en konto på det gamle ReCALL?" }.each do |locale, text|
      get new_user_session_path(locale: locale)

      assert_select ".notification", text: /#{Regexp.escape(text)}/ do
        assert_select "a[href^='#{new_user_password_path}']"
      end
    end
  end

  test "the owner chooses a password through the link in the email and is signed in" do
    perform_enqueued_jobs { post user_password_path, params: { user: { email: @user.email.upcase } } }
    assert_redirected_to new_user_session_path

    get edit_user_password_path(reset_password_token: token_in_email)
    assert_response :success
    put user_password_path, params: { user: { reset_password_token: token_in_email, password: NEW_PASSWORD, password_confirmation: NEW_PASSWORD } }

    get edit_user_registration_path
    assert_response :success
    assert @user.reload.valid_password?(NEW_PASSWORD)
  end

  test "the email is in the language of the page and says how long the link works" do
    { "en" => [ "iReCALL: choose a new password", "6 hours" ], "da" => [ "iReCALL: vælg en ny adgangskode", "6 timer" ] }.each do |locale, (subject, hours)|
      perform_enqueued_jobs { post user_password_path(locale: locale), params: { user: { email: @user.email } } }

      mail = ActionMailer::Base.deliveries.last
      assert_equal subject, mail.subject
      assert_includes mail.body.decoded, hours
      assert_no_match(/translation missing/i, mail.body.decoded)
    end
  end

  private

  def token_in_email
    link = Nokogiri::HTML(ActionMailer::Base.deliveries.last.body.decoded).at_css("a[href*=reset_password_token]")["href"]
    Rack::Utils.parse_query(URI(link).query).fetch("reset_password_token")
  end
end
