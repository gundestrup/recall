require "test_helper"

class IconsHelperTest < ActionView::TestCase
  include IconsHelper
  include Rails.application.routes.url_helpers

  # Helper to temporarily swap a frozen constant for testing validation error paths
  def with_constant_swap(mod, const_name, new_value)
    original = mod.const_get(const_name)
    mod.send(:remove_const, const_name)
    mod.const_set(const_name, new_value)
    yield
  ensure
    mod.send(:remove_const, const_name) rescue nil
    mod.const_set(const_name, original)
  end

  # --- icon_mapping ---

  test "icon_mapping returns hash of icon mappings" do
    mapping = icon_mapping
    assert mapping.is_a?(Hash)
    assert_not_empty mapping
  end

  test "icon_mapping maps edit to square-pen" do
    assert_equal "square-pen", icon_mapping[:edit]
  end

  # --- lucide_icon ---

  test "lucide_icon renders icon with default options" do
    icon = lucide_icon(:edit)
    assert_not_nil icon
    assert_includes icon, "lucide-icon"
    assert_includes icon, "icon-size-md"
  end

  test "lucide_icon accepts size option" do
    icon = lucide_icon(:edit, size: :sm)
    assert_not_nil icon
    assert_includes icon, "icon-size-sm"
  end

  test "lucide_icon accepts class option" do
    icon = lucide_icon(:edit, class: "custom-class")
    assert_includes icon, "custom-class"
  end

  test "lucide_icon falls back to name with dashes for unmapped icons" do
    # Use a real Lucide icon name that is not in our semantic mapping
    icon = lucide_icon(:plus)
    assert_includes icon, "lucide-plus"
  end

  test "lucide_icon converts underscores in unmapped names to dashes" do
    icon = lucide_icon(:arrow_up)
    assert_includes icon, "lucide-arrow-up"
  end

  test "lucide_icon accepts string name" do
    icon = lucide_icon("edit")
    assert_includes icon, "lucide-icon"
  end

  test "lucide_icon with invalid size does not add a configured size class" do
    icon = lucide_icon(:edit, size: :invalid_size)
    assert_includes icon, "lucide-icon"
    assert_not_includes icon, "icon-size-invalid_size"
  end

  test "lucide_icon with a configured size class skips the default size" do
    icon = lucide_icon(:edit, class: "icon-size-xs")
    assert_includes icon, "icon-size-xs"
    assert_not_includes icon, "icon-size-md"
  end

  test "lucide_icon keeps its default size with a Bulma color helper" do
    icon = lucide_icon(:edit, class: "has-text-info")

    assert_includes icon, "has-text-info"
    assert_includes icon, "icon-size-md"
  end

  test "lucide_icon passes through extra options" do
    icon = lucide_icon(:edit, "data-test" => "value")
    assert_includes icon, "data-test"
  end

  # --- icon_tag and tooltip_data ---

  test "icon_tag puts the icon in a Bulma container" do
    span = Nokogiri::HTML5.fragment(icon_tag(:pile, size: :lg, class: "is-small mr-2", data: { test: "yes" })).at_css("span")

    assert_equal "icon is-small mr-2", span["class"]
    assert_equal "yes", span["data-test"]
    assert_equal "lucide-icon lucide-layers icon-size-lg", span.at_css("svg")["class"]
    assert_equal "icon", Nokogiri::HTML5.fragment(icon_tag(:pile)).at_css("span")["class"]
  end

  test "tooltip_data keeps the controllers and actions a button already has" do
    data = tooltip_data(controller: "dark-mode", action: "dark-mode#toggle", turbo: false)

    assert_equal "tooltip dark-mode", data[:controller]
    assert_equal false, data[:turbo]
    button = Nokogiri::HTML5.fragment(tag.button(data: data)).at_css("button")
    assert_equal %w[pointerenter->tooltip#show dark-mode#toggle], button["data-action"].split.values_at(0, -1)
  end

  test "an icon-only button has a label and a tooltip but no title" do
    [ action_icon_button(:edit, "/test"), action_icon_button(:edit, "/test", title: "Edit this item", method: :patch) ].each do |html|
      button = Nokogiri::HTML5.fragment(html).at_css("a, button")
      assert_equal "Edit this item", button["aria-label"]
      assert_equal "tooltip", button["data-controller"]
      assert_nil button["title"], "the browser would show a second tooltip"
    end
  end

  # --- validate_icon_button_config ---

  test "validate_icon_button_config raises error for invalid size" do
    assert_raises ArgumentError do
      validate_icon_button_config(:edit, :invalid_size)
    end
  end

  test "validate_icon_button_config raises error for invalid action" do
    assert_raises ArgumentError do
      validate_icon_button_config(:invalid_action, :md)
    end
  end

  test "validate_icon_button_config returns configs for valid inputs" do
    size_config, color_config = validate_icon_button_config(:edit, :md)
    assert_not_nil size_config
    assert_not_nil color_config
    assert_equal "icon-size-md", size_config["icon"]
    assert_equal "info", color_config[:bg]
    assert_equal "text-info", color_config[:text]
  end

  test "validate_icon_button_config accepts all valid sizes" do
    [ :xs, :sm, :md, :lg, :xl, :xxl ].each do |size|
      size_config, _ = validate_icon_button_config(:edit, size)
      assert_not_nil size_config
    end
  end

  # --- action_icon_button ---

  test "action_icon_button renders button with icon" do
    button = action_icon_button(:edit, "/test", size: :lg)
    assert_not_nil button
    assert_includes button, "lucide-icon"
    assert_includes button, "button"
    assert_includes button, "is-large"
  end

  test "action_icon_button accepts link options" do
    button = action_icon_button(:edit, "/test", size: :md, data: { turbo: false })
    assert_not_nil button
    assert_includes button, "data-turbo"
  end

  test "action_icon_button uses default size lg" do
    button = action_icon_button(:edit, "/test")
    assert_includes button, "is-large"
  end

  test "action_icon_button uses Bulma color classes" do
    button = action_icon_button(:edit, "/test", size: :md)
    assert_includes button, "is-info"
    assert_includes button, "is-light"
  end

  # --- submit_button ---

  test "submit_button renders submit button with icon" do
    button = submit_button(:save, "Save", size: :md)
    assert_not_nil button
    assert_includes button, "type=\"submit\""
    assert_includes button, "Save"
  end

  test "submit_button accepts custom classes" do
    button = submit_button(:save, "Save", size: :md, class: "custom-class")
    assert_includes button, "custom-class"
  end

  test "submit_button renders without text" do
    button = submit_button(:save, nil, size: :md)
    assert_not_nil button
    assert_includes button, "type=\"submit\""
  end

  test "submit_button uses default size md" do
    button = submit_button(:save, "Save")
    assert_includes button, "type=\"submit\""
  end

  test "submit_button uses Bulma color classes" do
    button = submit_button(:save, "Save", size: :md)
    assert_includes button, "is-success"
    assert_includes button, "is-light"
  end

  # --- action_button ---

  test "action_button renders link button with icon and text" do
    button = action_button(:edit, "Edit", "/test", size: :md)
    assert_not_nil button
    assert_includes button, "Edit"
    assert_includes button, "lucide-icon"
  end

  test "action_button accepts custom classes" do
    button = action_button(:edit, "Edit", "/test", size: :md, class: "custom-class")
    assert_includes button, "custom-class"
  end

  test "action_button renders without text when text is nil" do
    button = action_button(:edit, nil, "/test", size: :md)
    assert_not_nil button
    assert_includes button, "lucide-icon"
    assert_no_match(/<span[^>]*>Edit<\/span>/, button)
  end

  test "action_button renders without text when text is empty" do
    button = action_button(:edit, "", "/test", size: :md)
    assert_not_nil button
    assert_no_match(/<span[^>]*>Edit<\/span>/, button)
  end

  test "action_button uses default size md" do
    button = action_button(:edit, "Edit", "/test")
    assert_includes button, "Edit"
  end

  test "action_button uses Bulma color classes" do
    button = action_button(:edit, "Edit", "/test", size: :md)
    assert_includes button, "is-info"
    assert_includes button, "is-light"
  end

  # --- links and buttons ---

  test "action helpers render a link when nothing is changed" do
    [ action_button(:edit, "Edit", "/test"), action_icon_button(:edit, "/test", method: :get) ].each do |html|
      assert_match(/\A<a /, html)
    end
  end

  test "action helpers render a button in a form for a changing request" do
    [
      action_button(:delete, "Delete", "/test", method: :delete, confirm: "Sure?", data: { turbo_stream: true }),
      action_icon_button(:delete, "/test", title: "Delete", method: :delete, confirm: "Sure?", data: { turbo_stream: true }),
    ].each do |html|
      form = Nokogiri::HTML5.fragment(html).at_css("form[action='/test'][method='post']")
      assert_equal "delete", form.at_css("input[name='_method']")["value"]

      button = form.at_css("button[type='submit']")
      assert_equal "Sure?", button["data-turbo-confirm"]
      assert_equal "true", button["data-turbo-stream"]
      assert_equal "Delete", button["aria-label"]
      assert_includes button["class"], "is-danger"
    end
  end

  test "a button carries the token of its user, but never inside a fragment that is cached for everyone" do
    define_singleton_method(:protect_against_forgery?) { true }
    define_singleton_method(:request_forgery_protection_token) { :authenticity_token }
    define_singleton_method(:form_authenticity_token) { |**| "secret" }

    assert_includes action_button(:delete, "Delete", "/test", method: :delete), 'value="secret"'
    ActionView::Helpers::CacheHelper::CachingRegistry.track_caching do
      assert_not_includes action_button(:delete, "Delete", "/test", method: :delete), "authenticity_token"
    end
  end

  # --- tooltip_message_for / TooltipMessages ---

  test "tooltip_message_for returns message for action" do
    message = tooltip_message_for(:edit)
    assert_not_nil message
  end

  test "tooltip_message_for accepts context parameter" do
    message = tooltip_message_for(:edit, context: :card)
    assert_not_nil message
  end

  test "TooltipMessages.message_for returns message for action" do
    message = IconsHelper::TooltipMessages.message_for(:edit)
    assert_equal "Edit this item", message
  end

  test "TooltipMessages.message_for accepts context parameter" do
    message = IconsHelper::TooltipMessages.message_for(:save, context: :new)
    assert_equal "Create new resource", message
  end

  test "TooltipMessages.message_for accepts locale parameter" do
    message = IconsHelper::TooltipMessages.message_for(:edit, locale: :da)
    assert_equal "Rediger dette element", message
  end

  test "TooltipMessages.message_for accepts context and locale" do
    message = IconsHelper::TooltipMessages.message_for(:save, context: :new, locale: :da)
    assert_equal "Opret nyt element", message
  end

  test "TooltipMessages.message_for falls back to humanize for unknown action" do
    message = IconsHelper::TooltipMessages.message_for(:unknown_action)
    assert_equal "Unknown action", message
  end

  test "TooltipMessages.message_for falls back to humanize for unknown context" do
    message = IconsHelper::TooltipMessages.message_for(:edit, context: :nonexistent)
    assert_equal "Edit", message
  end

  test "every icon action has a tooltip text in every language" do
    I18n.available_locales.each do |locale|
      IconsHelper::IconConfig::ICON_MAPPING.each_key do |action|
        assert_kind_of String, I18n.t("tooltips.#{action}", locale: locale, default: nil), "#{locale}: tooltips.#{action}"
      end
    end
  end

  test "the English tooltips match the icon configuration" do
    IconsHelper::IconConfig::TOOLTIPS.each do |action, tooltip|
      assert_equal tooltip, IconsHelper::TooltipMessages.message_for(action, locale: :en)
    end
  end

  test "a button with text has a title only when it is given one" do
    [ submit_button(:save, "Save"), action_button(:edit, "Edit", "/test"), action_button(:delete, "Delete", "/test", method: :delete) ].each do |html|
      assert_no_match(/title=/, html)
    end

    assert_includes submit_button(:save, "Save", title: "Extra help"), 'title="Extra help"'
    assert_includes action_button(:learn, "Learn", "/test", title: "Extra help"), 'title="Extra help"'
  end

  # --- IconConfig constants ---

  test "IconConfig validates on load" do
    assert IconsHelper::IconConfig::ICONS_CONFIG.present?
    assert IconsHelper::IconConfig::SIZES_CONFIG.present?
  end

  test "IconConfig has required constants" do
    assert_not_nil IconsHelper::IconConfig::COLORS
    assert_not_nil IconsHelper::IconConfig::ICON_MAPPING
    assert_not_nil IconsHelper::IconConfig::SIZES
    assert_not_nil IconsHelper::IconConfig::TOOLTIPS
  end

  test "IconConfig constants are frozen" do
    assert IconsHelper::IconConfig::COLORS.frozen?
    assert IconsHelper::IconConfig::ICON_MAPPING.frozen?
    assert IconsHelper::IconConfig::SIZES.frozen?
  end

  test "IconConfig ICON_MAPPING contains symbol keys" do
    assert_includes IconsHelper::IconConfig::ICON_MAPPING.keys, :edit
    assert_includes IconsHelper::IconConfig::ICON_MAPPING.keys, :save
  end

  test "IconConfig COLORS has bg and text keys" do
    edit_colors = IconsHelper::IconConfig::COLORS[:edit]
    assert_equal "info", edit_colors[:bg]
    assert_equal "text-info", edit_colors[:text]
  end

  test "IconConfig TOOLTIPS maps actions to tooltip strings" do
    assert_equal "Edit this item", IconsHelper::IconConfig::TOOLTIPS[:edit]
  end

  test "IconConfig SIZES has symbol keys" do
    assert IconsHelper::IconConfig::SIZES.key?(:md)
    assert IconsHelper::IconConfig::SIZES.key?(:lg)
  end

  # --- IconConfig validation: validate_config! ---

  test "validate_config! passes with valid config" do
    assert_nothing_raised do
      IconsHelper::IconConfig.validate_config!
    end
  end

  # --- IconConfig validation: validate_icons_config! error paths ---

  test "validate_icons_config! raises for missing lucide" do
    invalid_config = { "test" => { "bg" => "error", "text" => "text-error", "tooltip" => "Test", "category" => "test" } }
    with_constant_swap(IconsHelper::IconConfig, :ICONS_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_icons_config!
      end
    end
  end

  test "validate_icons_config! raises for missing bg color" do
    invalid_config = { "test" => { "lucide" => "test-icon", "text" => "text-error", "tooltip" => "Test", "category" => "test" } }
    with_constant_swap(IconsHelper::IconConfig, :ICONS_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_icons_config!
      end
    end
  end

  test "validate_icons_config! raises for missing text color" do
    invalid_config = { "test" => { "lucide" => "test-icon", "bg" => "error", "tooltip" => "Test", "category" => "test" } }
    with_constant_swap(IconsHelper::IconConfig, :ICONS_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_icons_config!
      end
    end
  end

  test "validate_icons_config! raises for missing tooltip" do
    invalid_config = { "test" => { "lucide" => "test-icon", "bg" => "error", "text" => "text-error", "category" => "test" } }
    with_constant_swap(IconsHelper::IconConfig, :ICONS_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_icons_config!
      end
    end
  end

  test "validate_icons_config! raises for missing category" do
    invalid_config = { "test" => { "lucide" => "test-icon", "bg" => "error", "text" => "text-error", "tooltip" => "Test" } }
    with_constant_swap(IconsHelper::IconConfig, :ICONS_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_icons_config!
      end
    end
  end

  # --- IconConfig validation: validate_sizes_config! error paths ---

  test "validate_sizes_config! raises for missing icon size" do
    invalid_config = { "test" => { "container" => "size-10", "description" => "Test", "usage" => "Test" } }
    with_constant_swap(IconsHelper::IconConfig, :SIZES_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_sizes_config!
      end
    end
  end

  test "validate_sizes_config! raises for missing container size" do
    invalid_config = { "test" => { "icon" => "size-6", "description" => "Test", "usage" => "Test" } }
    with_constant_swap(IconsHelper::IconConfig, :SIZES_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_sizes_config!
      end
    end
  end

  test "validate_sizes_config! raises for missing description" do
    invalid_config = { "test" => { "icon" => "size-6", "container" => "size-10", "usage" => "Test" } }
    with_constant_swap(IconsHelper::IconConfig, :SIZES_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_sizes_config!
      end
    end
  end

  test "validate_sizes_config! raises for missing usage" do
    invalid_config = { "test" => { "icon" => "size-6", "container" => "size-10", "description" => "Test" } }
    with_constant_swap(IconsHelper::IconConfig, :SIZES_CONFIG, invalid_config) do
      assert_raises(StandardError) do
        IconsHelper::IconConfig.validate_sizes_config!
      end
    end
  end
end
