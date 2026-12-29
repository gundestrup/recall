# Methods added to this helper will be available to all templates in the application.
module ApplicationHelper
  # Small SVG flags shown in the language switch. A locale without a flag simply shows no icon.
  LOCALE_FLAGS = { en: "flags/en.svg", da: "flags/dk.svg" }.freeze

  def locale_flag(locale)
    path = LOCALE_FLAGS[locale.to_sym]
    return unless path

    image_tag(path, alt: "", width: 20, height: 14, class: "language-flag", aria: { hidden: true })
  end

  # The name of the site with a blue i, for a green background. The lighter blue of the icons cannot be read there.
  def brand_name
    safe_join([ tag.span("i", class: "has-text-link-40"), "ReCALL" ])
  end

  # This page in another language. A page that answers a refused form has an address that only takes POST, so there
  # the link leads back to the page with the form.
  def language_path(locale)
    return "#{request.path}?#{request.query_parameters.merge("locale" => locale.to_s).to_query}" if request.get? || request.head?

    "#{form_page_path}?#{{ locale: locale }.to_query}"
  end

  def navbar_item_attributes(section, extra_classes: nil, title: nil)
    active = navbar_active?(section)
    classes = [ "navbar-item", extra_classes, ("is-active" if active) ].compact.join(" ")
    attributes = { class: classes }
    attributes[:title] = title if title
    attributes[:aria] = { current: "page" } if active
    attributes
  end

  def navbar_active?(section)
    case section
    when :home
      controller_path == "info" && action_name == "index"
    when :search
      controller_path == "search"
    when :categories
      controller_path.in?(%w[categories category_types category_learning piles cards])
    when :getting_started
      controller_path == "info" && action_name == "getting_started"
    when :statistics
      controller_path == "info" && action_name == "statistics"
    when :learning
      controller_path == "info" && action_name == "learning"
    when :admin
      controller_path.start_with?("admin/")
    when :account
      controller_path.in?(%w[users users/registrations])
    else
      false
    end
  end

  # Browsers name the page the form was on, unless that was itself the answer to a refused form.
  def form_page_path
    path = URI.parse(request.referer.to_s).path
    return root_path(locale: nil) if path.blank?

    route = Rails.application.routes.recognize_path(path, method: :get)
    route[:action] == "error404" ? root_path(locale: nil) : path
  rescue URI::InvalidURIError, ActionController::RoutingError
    root_path(locale: nil)
  end

  # Localized screenshot lookup — variants live at images/<dir>/<locale>/<name>
  # (see lib/tasks/screenshots.rake). Falls back to English for locales without a set.
  def localized_image(dir, name)
    localized = "#{dir}/#{I18n.locale}/#{name}"
    return localized if Rails.root.join("app", "assets", "images", localized).exist?

    "#{dir}/en/#{name}"
  end
end
