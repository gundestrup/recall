# frozen_string_literal: true

# Be sure to restart your server when you modify this file.

# Switches off browser features that the app does not use, for its own pages and any frame in them. Sent as a plain
# header: Rails' permissions_policy still writes the old Feature-Policy header.
# https://developer.mozilla.org/en-US/docs/Web/HTTP/Headers/Permissions-Policy
Rails.application.config.action_dispatch.default_headers["Permissions-Policy"] =
  %w[accelerometer camera display-capture geolocation gyroscope magnetometer microphone midi payment usb]
    .map { |feature| "#{feature}=()" }.join(", ")
