# Icons helper for Lucide icon system
# Provides mapping and rendering utilities for consistent icon usage throughout the application
module IconsHelper
  # Icon configuration - single source of truth loaded from YAML files
  module IconConfig
    # Load configuration from YAML files
    ICONS_CONFIG = YAML.load_file(Rails.root.join("config", "icons_config.yml"))["icons"].freeze
    SIZES_CONFIG = YAML.load_file(Rails.root.join("config", "icons_size_config.yml"))["sizes"].freeze

    # Auto-generate derived constants with symbol keys
    COLORS = ICONS_CONFIG.transform_keys(&:to_sym).transform_values { |v| { bg: v["bg"], text: v["text"] } }.freeze
    ICON_MAPPING = ICONS_CONFIG.transform_keys(&:to_sym).transform_values { |v| v["lucide"] }.freeze
    SIZES = SIZES_CONFIG.transform_keys(&:to_sym).freeze
    TOOLTIPS = ICONS_CONFIG.transform_keys(&:to_sym).transform_values { |v| v["tooltip"] }.freeze

    # Validation methods
    def self.validate_config!
      validate_icons_config!
      validate_sizes_config!
    end

    def self.validate_icons_config!
      ICONS_CONFIG.each do |action, config|
        unless config["lucide"]
          raise I18n.t("errors.icon_config.missing_lucide", action: action)
        end
        unless config["bg"]
          raise I18n.t("errors.icon_config.missing_bg_color", action: action)
        end
        unless config["text"]
          raise I18n.t("errors.icon_config.missing_text_color", action: action)
        end
        unless config["tooltip"]
          raise I18n.t("errors.icon_config.missing_tooltip", action: action)
        end
        unless config["category"]
          raise I18n.t("errors.icon_config.missing_category", action: action)
        end
      end
    end

    def self.validate_sizes_config!
      SIZES_CONFIG.each do |size, config|
        unless config["icon"]
          raise I18n.t("errors.size_config.missing_icon_size", size: size)
        end
        unless config["container"]
          raise I18n.t("errors.size_config.missing_container_size", size: size)
        end
        unless config["description"]
          raise I18n.t("errors.size_config.missing_description", size: size)
        end
        unless config["usage"]
          raise I18n.t("errors.size_config.missing_usage", size: size)
        end
      end
    end
  end

  # Validate configuration on load
  IconConfig.validate_config!

  # Tooltip messages module for translation-ready tooltip text
  module TooltipMessages
    extend self

    def message_for(action, context: nil, locale: I18n.locale)
      # Flat keys: a nested "save.new" would turn "tooltips.save" into a hash instead of a text.
      key = "tooltips.#{[ action, context ].compact.join("_")}"
      fallback = if context.nil?
                   IconConfig::TOOLTIPS[action.to_sym] || action.to_s.humanize
      elsif action.to_sym == :save && context.to_sym == :new
                   "Create new resource"
      else
                   action.to_s.humanize
      end

      I18n.t(key, locale: locale,
             default: I18n.t(key, locale: :en,
             default: fallback))
    end
  end

  # Make TooltipMessages accessible as a helper method
  def tooltip_message_for(action, context: nil)
    TooltipMessages.message_for(action, context: context)
  end

  # Get icon mapping from centralized IconConfig
  def icon_mapping
    IconConfig::ICON_MAPPING
  end

  def lucide_icon(name, options = {})
    # Map our semantic names to Lucide names using centralized config
    icon_name = icon_mapping[name.to_sym] || name.to_s.tr("_", "-")

    # If size parameter is provided, look up the icon class from size config
    if options[:size]
      size_config = IconConfig::SIZES[options[:size].to_sym]
      if size_config
        # Merge the size class from config into options
        options = options.merge(class: [ options[:class], size_config["icon"] ].compact.join(" "))
      end
    end

    # Build CSS classes - remove icon-md to avoid CSS conflicts
    css_class = build_icon_classes(icon_name, options)

    # Use lucide-rails gem directly with method chaining to avoid recursion
    # Call the gem's lucide_icon method through the module
    LucideRails::RailsHelper.instance_method(:lucide_icon).bind_call(self, icon_name, class: css_class, **options.except(:class, :size))
  end

  # An icon in Bulma's container. The options belong to the container, except for the size of the icon:
  #   icon_tag(:pile, class: "is-small has-text-info mr-2")
  def icon_tag(name, size: nil, **options)
    options[:class] = token_list("icon", options[:class])
    content_tag(:span, lucide_icon(name, { size: size }.compact), options)
  end

  # Data attributes for an icon-only button, whose aria-label then appears as a tooltip.
  def tooltip_data(data = {})
    data.merge(
      controller: token_list("tooltip", data[:controller]),
      action: token_list("pointerenter->tooltip#show pointerleave->tooltip#hideSoon",
                         "focus->tooltip#show blur->tooltip#hide click->tooltip#hide", data[:action]),
    )
  end

  def icon_label(action, text = nil, **icon_options)
    parts = [ icon_tag(action, **icon_options) ]
    parts << content_tag(:span, text) if text.present?
    safe_join(parts)
  end

  # Shared validation and configuration for icon buttons
  def validate_icon_button_config(action, size)
    size_config = IconConfig::SIZES[size]
    color_config = IconConfig::COLORS[action.to_sym]

    unless size_config
      raise ArgumentError, I18n.t("validation.invalid_size", size: size, available_sizes: IconConfig::SIZES.keys.join(", "))
    end

    unless color_config
      raise ArgumentError, I18n.t("validation.invalid_action", action: action, available_actions: IconConfig::COLORS.keys.join(", "))
    end

    [ size_config, color_config ]
  end

  def action_icon_button(action, path, size: :lg, method: nil, confirm: nil, color: nil, title: nil, **link_options)
    size_config, color_config = validate_icon_button_config(action, size)
    classes = [ "button", size_config["button"], color || bulma_button_color(color_config), link_options.delete(:class) ].compact.join(" ")
    link_options[:class] = classes
    link_options[:aria] = { label: title || tooltip_message_for(action) }.merge(link_options[:aria] || {})
    link_options[:data] = tooltip_data(link_options[:data] || {})

    link_or_button_to path, method: method, confirm: confirm, **link_options do
      icon_tag(action, size: size, class: size_config["container"])
    end
  end

  def submit_button(action, text = nil, size: :md, color: nil, **button_options)
    size_config, color_config = validate_icon_button_config(action, size)
    custom_classes = button_options.delete(:class) || ""

    button_options[:class] = [ "button", size_config["button"], color || bulma_button_color(color_config), custom_classes ].compact.join(" ")

    button_tag(type: "submit", **button_options) do
      icon_label(action, text, size: size, class: size_config["container"])
    end
  end

  def action_button(action, text, path, size: :md, method: nil, confirm: nil, color: nil, **link_options)
    size_config, color_config = validate_icon_button_config(action, size)
    custom_classes = link_options.delete(:class) || ""
    link_options[:class] = [ "button", size_config["button"], color || bulma_button_color(color_config), custom_classes ].compact.join(" ")
    link_options[:aria] = { label: text }.merge(link_options[:aria] || {})

    link_or_button_to path, method: method, confirm: confirm, **link_options do
      icon_label(action, text, size: size, class: size_config["container"])
    end
  end

  private

  # Links only navigate. An action that changes something is a real button in its own form.
  def link_or_button_to(path, method: nil, confirm: nil, **options, &block)
    options[:data] = { turbo_confirm: confirm }.compact.merge(options[:data] || {})
    return link_to(path, **options, &block) if method.nil? || method.to_sym == :get

    # Cached rows are shared between users, so one user's token must not end up in them. Turbo sends the token
    # of the page as a header.
    options[:authenticity_token] = false if caching?
    button_to(path, method: method, **options, &block)
  end

  # :reek:TooManyStatements { max_statements: 8 }
  # :reek:DuplicateMethodCall
  def build_icon_classes(icon_name, options)
    base_class = "lucide-icon lucide-#{icon_name}"
    size_class = determine_size_class(options)
    classes = [ base_class, size_class, options[:class] ].compact
    classes.join(" ")
  end

  def determine_size_class(options)
    return nil if should_skip_size_class?(options)
    "icon-size-md"
  end

  def should_skip_size_class?(options)
    options[:size] ||
    options[:class]&.match?(/(?:^|\s)(?:icon-size-|size-|w-|h-)/)
  end

  def bulma_button_color(color_config)
    color = { "accent" => "primary", "error" => "danger", "neutral" => "light" }.fetch(color_config[:bg], color_config[:bg])
    return "is-light" if color == "light"
    return "is-primary" if color == "primary"

    "is-#{color} is-light"
  end
end
