# frozen_string_literal: true

# Sent when someone signs up with an address that already has an account. The sign-up form says the same as for a new
# address, so only the owner of the address learns this.
class AccountMailer < ApplicationMailer
  self.delivery_job = AccountMailJob

  def already_registered(user)
    @user = user
    mail to: user.email, subject: t(".subject")
  end
end
