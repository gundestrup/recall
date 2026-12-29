# frozen_string_literal: true

# Sets I18n.locale for one request and puts it back afterwards, so it cannot leak into the next
# request served by the same thread. The language comes from, in order: the `?locale=` parameter,
# the signed-in user's saved choice, the Accept-Language header, then the default.
#
# Only the parameter is part of the URL, so only it is safe for a shared cache to key on. A guest
# page chosen by Accept-Language carries `Vary: Accept-Language`; see docs/caching.md.
module LocaleSwitching
  extend ActiveSupport::Concern

  BROWSER = "browser"

  included do
    around_action :switch_locale
    helper_method :available_locales
  end

  private

  def switch_locale(&)
    @request_locale = requested_locale
    I18n.with_locale(@request_locale, &)
  end

  def requested_locale
    return forget_choice if params[:locale] == BROWSER

    from_param = supported(params[:locale])
    return remember_choice(from_param) if from_param
    return supported(account.locale) || browser_locale if account

    browser_locale
  end

  def browser_locale
    add_vary "Accept-Language"
    from_header = request.headers["Accept-Language"].to_s.split(",").filter_map do |entry|
      tag, quality = entry.strip.split(";q=")
      [ tag.to_s[0, 2].downcase, (quality || 1).to_f ]
    end.sort_by { |_, quality| -quality }.map(&:first)
    from_header.filter_map { |tag| supported(tag) }.first || I18n.default_locale
  end

  # "Browser" drops the saved choice and goes back to following Accept-Language.
  def forget_choice
    account.update_column(:locale, nil) if account&.locale
    browser_locale
  end

  # An explicit choice by a signed-in user is saved, so it follows them to other devices.
  def remember_choice(locale)
    account.update_column(:locale, locale.to_s) if account && account.locale != locale.to_s
    locale
  end

  def supported(value)
    locale = value.to_s.presence&.to_sym
    locale if locale && I18n.available_locales.include?(locale)
  end

  # Some controllers (robots.txt) run without Warden, so there is no user to ask.
  # Reads the user who is already signed in. current_user would run Warden's strategies, which on the
  # sign-in POST logs the user in before the CSRF check and makes that check fail.
  def account = request.env["warden"]&.user(:user)

  def available_locales = I18n.available_locales
end
