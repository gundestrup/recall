# frozen_string_literal: true

require "test_helper"

class AccountMailTest < ActionDispatch::IntegrationTest
  include SwapMethodHelper

  setup { ActionMailer::Base.deliveries.clear }

  NEW_USER = { email: "new@example.com", name: "Nina", title: "stud.med", password: "password1234", password_confirmation: "password1234" }.freeze

  test "signing up queues the confirmation email and the queue sends it" do
    assert_enqueued_with(job: AccountMailJob) do
      post user_registration_path, params: { user: NEW_USER }
      assert_empty ActionMailer::Base.deliveries, "nothing is sent while the visitor waits"
    end

    assert_emails(1) { perform_enqueued_jobs }
    assert_equal [ NEW_USER[:email] ], ActionMailer::Base.deliveries.last.to
  end

  test "a mail server that is down gives no error page, and the email is tried again" do
    swap_method(Mail::TestMailer, :new, ->(*) { raise Errno::ECONNREFUSED }) do
      post user_registration_path, params: { user: NEW_USER }
      assert_response :redirect

      assert_enqueued_with(job: AccountMailJob) { perform_enqueued_jobs(only: AccountMailJob) }
    end
  end

  test "the secret link is kept out of the log" do
    assert_not AccountMailJob.log_arguments?
  end
end
