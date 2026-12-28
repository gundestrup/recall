require "test_helper"

class ApplicationMailerTest < ActionMailer::TestCase
  test "inherits from ActionMailer base" do
    assert_operator ApplicationMailer, :<, ActionMailer::Base
  end

  test "sends from the same address as the sign-up mails" do
    assert_equal Devise.mailer_sender, ApplicationMailer.default_params[:from]
  end

  test "uses the mailer layout" do
    assert_equal "mailer", ApplicationMailer._layout
  end
end
