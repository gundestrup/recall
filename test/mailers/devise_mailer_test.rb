require "test_helper"

class DeviseMailerTest < ActionMailer::TestCase
  fixtures :users

  setup do
    @user = users(:two)
    @user.update!(confirmed_at: nil, confirmation_token: "test_token")
  end

  test "confirmation instructions generate an email with the confirmation link" do
    email = Devise::Mailer.confirmation_instructions(@user, "test_token")

    assert_equal [ @user.email ], email.to
    assert_equal [ Devise.mailer_sender ], email.from
    assert_includes email.body.to_s, "Welcome #{@user.email}!"
    assert_includes email.body.to_s, "Confirm my account"
    assert_includes email.body.to_s, "confirmation_token=test_token"
  end

  test "reset password instructions generate an email with the reset link" do
    email = Devise::Mailer.reset_password_instructions(@user, "reset_token")

    assert_equal [ @user.email ], email.to
    assert_equal [ Devise.mailer_sender ], email.from
    assert_includes email.body.to_s, "Hello #{@user.email}!"
    assert_includes email.body.to_s, "Change my password"
    assert_includes email.body.to_s, "reset_password_token=reset_token"
  end

  test "unlock instructions generate an email with the unlock link" do
    email = Devise::Mailer.unlock_instructions(@user, "unlock_token")

    assert_equal [ @user.email ], email.to
    assert_equal [ Devise.mailer_sender ], email.from
    assert_includes email.body.to_s, "Hello #{@user.email}!"
    assert_includes email.body.to_s, "Unlock my account"
    assert_includes email.body.to_s, "unlock_token=unlock_token"
  end

  test "password change generates an email notifying the user" do
    email = Devise::Mailer.password_change(@user)

    assert_equal [ @user.email ], email.to
    assert_equal [ Devise.mailer_sender ], email.from
    assert_includes email.body.to_s, "Hello #{@user.email}!"
    assert_includes email.body.to_s, "your password has been changed"
  end

  test "email change generates an email notifying the previous address" do
    old_email = "old@example.com"
    email = Devise::Mailer.email_changed(@user, to: old_email)

    assert_equal [ old_email ], email.to
    assert_equal [ Devise.mailer_sender ], email.from
    assert_includes email.body.to_s, "Hello #{old_email}!"
    assert_includes email.body.to_s, "your email has been changed to #{@user.email}"
  end

  teardown do
    ActionMailer::Base.deliveries.clear
  end
end
