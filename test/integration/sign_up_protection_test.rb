# frozen_string_literal: true

require "test_helper"

class SignUpProtectionTest < ActionDispatch::IntegrationTest
  ACCOUNT = { email: "new.person@example.com", name: "New Person", title: "Student",
              password: "a-long-password", password_confirmation: "a-long-password" }.freeze

  setup { ActionMailer::Base.deliveries.clear }

  test "a program that fills in the hidden field gets no account and no email" do
    assert_no_difference -> { User.count } do
      post user_registration_path, params: { user: ACCOUNT, website: "https://spam.example" }
    end

    assert_redirected_to new_user_registration_path
    assert_empty ActionMailer::Base.deliveries
    assert_no_enqueued_jobs only: AccountMailJob
    follow_redirect!
    assert_select "#flash-messages", text: /hidden field/
  end

  test "a person gets an account when the hidden field is empty" do
    assert_difference -> { User.count }, 1 do
      perform_enqueued_jobs { post user_registration_path, params: { user: ACCOUNT, website: "" } }
    end

    assert_equal [ ACCOUNT[:email] ], ActionMailer::Base.deliveries.last.to
  end

  test "the hidden field is out of reach for people and for screen readers" do
    get new_user_registration_path

    assert_select ".leave-empty[aria-hidden=true] input[name=website][tabindex='-1'][autocomplete=off]"
  end

  test "an account has no public page until its email address is confirmed" do
    post user_registration_path, params: { user: ACCOUNT }
    user = User.find_by!(email: ACCOUNT[:email])

    get user_path(user)
    assert_response :not_found

    user.confirm
    get user_path(user)
    assert_response :success
  end
end
