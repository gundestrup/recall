# frozen_string_literal: true

class Users::PasswordsController < Devise::PasswordsController
  include RateLimited

  throttle to: 3, within: 1.hour, name: "password_resets/ip", only: :create
  # A flood from many addresses must not run up the mail bill.
  throttle to: 100, within: 1.day, name: "password_resets/site", only: :create, by: -> { "everyone" }

  private

  # A password reset must not get around the code from the app: those who use one sign in afterwards.
  def sign_in_after_reset_password?
    !resource.otp_required_for_login && super
  end
end
