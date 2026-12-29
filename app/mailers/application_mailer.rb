# Base class for all application mailers
# Provides common mailer functionality including default settings and layouts
class ApplicationMailer < ActionMailer::Base
  default from: Devise.mailer_sender
  layout "mailer"
end
