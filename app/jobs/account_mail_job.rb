# frozen_string_literal: true

# Sends the account emails (confirm, reset password, unlock) in the background, so that a mail server that is down
# does not give the visitor an error page.
class AccountMailJob < ActionMailer::MailDeliveryJob
  # The queue is a separate database: wait until the account it sends to is saved.
  self.enqueue_after_transaction_commit = true
  # The arguments hold the secret part of the link in the email.
  self.log_arguments = false

  # Errors that may pass: eight tries over about an hour. Others, such as a refused address, fail at once.
  retry_on IOError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, Net::SMTPServerBusy,
    wait: :polynomially_longer, attempts: 8
  discard_on ActiveJob::DeserializationError
end
