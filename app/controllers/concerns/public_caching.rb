# frozen_string_literal: true

# Lets a shared cache (a reverse proxy or CDN) keep a public page for a visitor who has no
# session. Such a request gets no session cookie and no CSRF token, and the page is marked
# public for a short time for the shared cache only: the browser must ask again, otherwise a
# visitor who signs in would be shown the signed-out page from the browser's own cache.
#
# Vary: Cookie keeps the shared copy away from everyone who does send a cookie: a reverse proxy or CDN that caches
# public pages has no other way of telling a guest from a signed-in user.
#
# A request that carries the session cookie, a signed-in user, a search term, or a response
# that is not a success (redirect, 403, 404) is left alone and stays private. See docs/caching.md.
module PublicCaching
  extend ActiveSupport::Concern

  PUBLIC_CACHE_TTL = 1.minute

  included do
    after_action :stop_visitor_caching_unless_successful
    helper_method :visitor_cached?
  end

  class_methods do
    # Marks the given actions as cacheable for visitors without a session.
    def cache_publicly(ttl: PUBLIC_CACHE_TTL, **options)
      before_action(**options) { cache_for_visitors(ttl) }
    end
  end

  private

  def cache_for_visitors(ttl)
    return if params[:search].present? || request.cookies.key?(session_cookie_name) || user_signed_in?

    @visitor_cached = true
    request.session_options[:skip] = true
    expires_in 0, public: true, "s-maxage": ttl.to_i
    response.headers["X-Accel-Expires"] = ttl.to_i.to_s
    add_vary "Cookie"
  end

  # Undo the public headers and bring the session back, so a flash message (for example
  # "not authorized") survives the redirect and nothing but a good page is shared.
  def stop_visitor_caching
    return unless @visitor_cached

    @visitor_cached = false
    request.session_options[:skip] = false
    response.headers.delete("X-Accel-Expires")
    response.cache_control.replace(private: true, no_store: true)
  end

  def stop_visitor_caching_unless_successful
    stop_visitor_caching unless response.successful?
  end

  def add_vary(name)
    response.headers["Vary"] = [ response.headers["Vary"], name ].compact_blank.join(", ")
  end

  def session_cookie_name
    Rails.application.config.session_options[:key]
  end

  # True when this response was prepared for a shared cache.
  def visitor_cached? = @visitor_cached.present?
end
