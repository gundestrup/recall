# frozen_string_literal: true

# Throttling built on Rails' rate_limit, replacing Rack::Attack. Counts live in the shared Rails cache
# (Solid Cache in production), so the limits hold across all Puma workers.
module RateLimited
  extend ActiveSupport::Concern

  class_methods do
    # throttle to: 5, within: 20.seconds, name: "logins/ip", only: :create
    def throttle(to:, within:, name:, by: nil, **options)
      rate_limit to: to, within: within, name: name, scope: "site", store: rate_limit_store,
        by: by || -> { request.remote_ip },
        with: -> { too_many_requests(within) },
        if: -> { Rails.configuration.x.rate_limiting },
        **options
    end

    # Tests give this a memory store, because their cache store discards everything.
    def rate_limit_store
      Rails.configuration.x.rate_limit_store || cache_store
    end
  end

  private

  def too_many_requests(retry_after)
    response.set_header("Retry-After", retry_after.to_i.to_s)
    render html: helpers.content_tag(:h1, I18n.t("rate_limited.title")) + helpers.content_tag(:p, I18n.t("rate_limited.body")),
      status: :too_many_requests, layout: false
  end

  # The email typed into a sign-in or password form, so one account can be throttled across many IPs.
  def submitted_email
    user = params[:user]
    email = user[:email] if user.respond_to?(:key?)
    email.to_s.strip.downcase.presence || request.remote_ip
  end
end
