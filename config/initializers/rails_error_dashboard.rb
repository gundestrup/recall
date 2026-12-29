# frozen_string_literal: true

# Rails Error Dashboard: errors are recorded in their own database and read by admins under /admin/errors.
# https://github.com/AnjanJ/rails_error_dashboard/blob/main/docs/guides/CONFIGURATION.md
RailsErrorDashboard.configure do |config|
  # The app's own sign-in decides, instead of the gem's HTTP Basic password. Anyone else gets "403 Forbidden".
  config.authenticate_with = -> { current_user&.has_role?(:admin) }
  config.user_model = "User"
  config.application_name = "ReCALL"

  # The deployed commit, which Kamal sets in the container: the image has no .git to read it from. The gem reads the
  # version from the VERSION file by itself.
  config.git_sha = ENV["KAMAL_VERSION"]

  config.use_separate_database = true
  config.database = :error_dashboard

  # Errors hold IP addresses and the id of who was signed in (see the privacy page). Passwords, tokens and email
  # addresses are filtered with the app's filter_parameters.
  config.filter_sensitive_data = true
  config.retention_days = 30

  # Written during the request, so an error is recorded even when the job worker is what broke, and nothing about
  # it passes through the job queue.
  config.async_logging = false

  # Nothing is sent anywhere: no email, chat, webhooks, issue trackers or AI services.
end

# The gem knows an email address by its name ("email=..."). In running text, such as a mail server's
# "550 <someone@example.com> unknown", it would be kept, so addresses are taken out here as well.
# Two of the fields are JSON, which writes "<" as "\u003c": such codes are kept whole, or the JSON would break. The
# lengths are limited, so that a long text without an address costs no time.
RailsErrorDashboard::Services::SensitiveDataFilter.singleton_class.prepend(Module.new do
  def filter_attributes(attributes)
    address = /(?<code>\\u\h{4}|\\.)|[[:word:].+%-]{1,64}(?:@|%40)[[:word:]-]{1,63}(?:\.[[:word:]-]{1,63})+/
    filtered = super
    self::FILTERED_FIELDS.each do |field|
      next unless filtered[field].is_a?(String)

      filtered[field] = filtered[field].gsub(address) { $~[:code] || self::FILTERED_REPLACEMENT }
    end
    filtered
  end
end)

# The dashboard's pages load their charts and styles from jsdelivr and Google Fonts (with integrity checks) and have
# inline scripts, which get a nonce. Only these pages may; the rest of the app keeps its strict policy.
Rails.application.config.to_prepare do
  RailsErrorDashboard::ApplicationController.class_eval do
    before_action do
      request.content_security_policy_nonce_generator = ->(_) { SecureRandom.base64(16) }
      request.content_security_policy_nonce_directives = %w[script-src]
    end

    content_security_policy do |policy|
      policy.script_src :self, "https://cdn.jsdelivr.net"
      policy.style_src :self, :unsafe_inline, "https://cdn.jsdelivr.net", "https://fonts.googleapis.com"
      policy.font_src :self, :data, "https://cdn.jsdelivr.net", "https://fonts.gstatic.com"
      policy.connect_src :self
    end
  end
end
