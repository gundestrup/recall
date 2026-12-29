# frozen_string_literal: true

require "test_helper"

class AccountSafetyTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:two)
    @user.update!(password: "password1234", password_confirmation: "password1234", confirmed_at: Time.current)
    ActionMailer::Base.deliveries.clear
  end

  def sign_up(email, **other)
    perform_enqueued_jobs do
      post user_registration_path, params: { user: { email: email, name: "Nina", title: "stud.med", password: "password1234",
                                                     password_confirmation: "password1234" }.merge(other) }
    end
  end

  test "signing up with a registered address looks like any sign-up and tells the owner" do
    sign_up "new@example.com"
    new_answer = [ response.status, response.location, flash[:notice] ]
    ActionMailer::Base.deliveries.clear

    assert_no_difference("User.count") { sign_up @user.email.upcase }

    assert_equal new_answer, [ response.status, response.location, flash[:notice] ]
    assert_equal [ [ @user.email ] ], ActionMailer::Base.deliveries.map(&:to)
    assert_equal "iReCALL: you already have an account", ActionMailer::Base.deliveries.last.subject
  end

  test "other mistakes are shown without saying that the address is registered" do
    sign_up @user.email, password_confirmation: "something else"

    assert_response :unprocessable_content
    assert_select ".notification.is-danger li", text: /Password confirmation/
    assert_no_match(/already been taken/, response.body)
    assert_empty ActionMailer::Base.deliveries
  end

  test "an owner who never confirmed gets the confirmation link again" do
    @user.update_columns(confirmed_at: nil)

    sign_up @user.email

    assert_match(/confirmation_token=/, ActionMailer::Base.deliveries.last.body.to_s)
  end

  test "changing the password or the address warns the old address" do
    old_email = @user.email
    sign_in @user

    perform_enqueued_jobs do
      put user_registration_path, params: { user: { password: "another-password-12", password_confirmation: "another-password-12",
                                                    current_password: "password1234" } }
    end
    assert_equal [ [ old_email ] ], ActionMailer::Base.deliveries.map(&:to)
    assert_match(/password has been changed/, ActionMailer::Base.deliveries.last.body.to_s)

    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs do
      put user_registration_path, params: { user: { email: "moved@example.com", current_password: "another-password-12" } }
    end
    warning = ActionMailer::Base.deliveries.find { |mail| mail.to == [ old_email ] }
    assert_match(/being changed to moved@example.com/, warning.body.to_s)
  end

  test "the warning emails are also written in Danish" do
    I18n.with_locale(:da) do
      assert_match(/Hvis det ikke var dig/, Devise::Mailer.password_change(@user).body.to_s)
      assert_match(/Hvis det ikke var dig/, Devise::Mailer.email_changed(@user).body.to_s)
      assert_equal "iReCALL: du har allerede en konto", AccountMailer.already_registered(@user).subject
      page = AccountMailer.already_registered(@user).html_part.body.to_s
      assert_includes page, '<html lang="da">'
      assert_includes page, "<title>iReCALL: du har allerede en konto</title>"
    end
  end

  test "deleting the account needs the password" do
    sign_in @user

    assert_no_difference("User.count") { delete user_registration_path }
    assert_no_difference("User.count") { delete user_registration_path, params: { current_password: "wrong" } }
    assert_redirected_to edit_user_registration_path
    assert_difference("User.count", -1) { delete user_registration_path, params: { current_password: "password1234" } }
  end

  test "pages switch off browser features the app does not use" do
    get root_path

    assert_includes response.headers["Permissions-Policy"], "camera=()"
  end
end
