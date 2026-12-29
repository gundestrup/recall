# frozen_string_literal: true

require "net/http"

# Cloudflare Turnstile: tells people from programs on the sign-up form. It is on when both keys are set
# (docs/authentication.md).
module Turnstile
  # Marks a token as made by the sign-up form.
  ACTION = "signup"
  ORIGIN = "https://challenges.cloudflare.com"
  VERIFY_URL = URI("#{ORIGIN}/turnstile/v0/siteverify")
  SCRIPT_URL = "#{ORIGIN}/turnstile/v0/api.js"

  class << self
    def enabled?
      site_key.present? && ENV["TURNSTILE_SECRET_KEY"].present?
    end

    def site_key
      ENV.fetch("TURNSTILE_SITE_KEY", nil)
    end

    # Whether Cloudflare accepts the token the widget put in the form. No answer counts as no: an open door would
    # let the programs in just when they cannot be checked.
    def passed?(token, ip)
      return false if token.blank? || token.to_s.length > 2048

      answer = verify(secret: ENV.fetch("TURNSTILE_SECRET_KEY"), response: token, remoteip: ip)
      answer["success"] == true && ours?(answer)
    rescue StandardError => error
      Rails.logger.error "[Turnstile] Could not check: #{error.class}: #{error.message}"
      false
    end

    private

    # The token must come from the sign-up form on one of the site's own names. Only checked where those names are
    # set (production): Cloudflare's test keys answer with made-up values.
    def ours?(answer)
      names = Array(Rails.application.config.x.turnstile_hostnames)
      return true if names.empty?

      answer["action"] == ACTION &&
        names.any? { |name| name.start_with?(".") ? answer["hostname"].to_s.end_with?(name) : answer["hostname"] == name }
    end

    def verify(fields)
      Net::HTTP.start(VERIFY_URL.host, VERIFY_URL.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
        JSON.parse(http.post(VERIFY_URL.path, URI.encode_www_form(fields), "Content-Type" => "application/x-www-form-urlencoded").body)
      end
    end
  end
end
