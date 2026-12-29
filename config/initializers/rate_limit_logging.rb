# frozen_string_literal: true

# Keeps the log line Rack::Attack used to write for throttled requests.
ActiveSupport::Notifications.subscribe("rate_limit.action_controller") do |*, payload|
  Rails.logger.warn "[RateLimit] Blocked #{payload[:request].remote_ip} to #{payload[:request].path} (#{payload[:name]})"
end
