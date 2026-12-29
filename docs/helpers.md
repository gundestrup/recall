<!-- Generated from docs/templates/README.helpers.md.erb. Edit the template, then run `make update-readmes`. -->

# Helper Methods

This document describes the view helpers available in the recall application.

## 🎯 Application Helpers

### ApplicationHelper

Located in `app/helpers/application_helper.rb`.

- **Locale flags**: `locale_flag(locale)` renders the small SVG flag for `en` or `da`.
- **Navigation**: `navbar_item_attributes(section, extra_classes:, title:)`, `navbar_active?(section)`.
- **Images**: `localized_image(dir, name)` finds the screenshot for the current language.

### FlashHelper

Located in `app/helpers/flash_helper.rb`.

```ruby
flash_timeout(:alert)
```

### IconsHelper

Located in `app/helpers/icons_helper.rb`.

```ruby
lucide_icon("heart")
lucide_icon("heart", size: "lg", class: "has-text-danger")
icon_tag(:pile, class: "is-small has-text-info mr-2") # the icon in Bulma's container
icon_label(:edit, "Edit")
action_icon_button(:edit, edit_card_path(card))
action_icon_button(:delete, card_path(card), method: :delete, confirm: "Are you sure?") # a real button in a form
submit_button(:save, "Save Changes")
action_button(:cancel, "Cancel", cards_path)
```

`icons_helper.rb` also provides `tooltip_data(data)` (the attributes that show an icon-only button's `aria-label` as a tooltip), `icon_mapping`, `tooltip_message_for(action, context:)` and the configuration validators.

### Specialized Helpers

- **RealtimeStreamsHelper** (`app/helpers/realtime_streams_helper.rb`): `realtime_streams_for`, `realtime_streams`, `realtime_streams_for_resource`, `realtime_admin?`, `owned_by_current_user?`, `stream_name_for`, `realtime_public?`.
- **LearningHelper** (`app/helpers/learning_helper.rb`): `learn_button_text` (Learn, with the number of due cards), `study_queue_for`, `review_button` and `recall_color`.
- **AdminHelper** (`app/helpers/admin_helper.rb`): `get_log_line_class` and `calculate_log_stats` for the log viewer.

## 🎨 Usage Examples

```erb
<% if can?(:update, card) %>
  <%= action_icon_button(:edit, edit_category_pile_card_path(category, pile, card)) %>
<% end %>

<% if current_user&.admin? %>
  <%= link_to "Admin", admin_root_path, **navbar_item_attributes(:admin) %>
<% end %>
```

### Flash Messages

```erb
<% flash.each do |type, message| %>
  <div class="notification" data-controller="flash" data-flash-timeout-value="<%= flash_timeout(type) %>">
    <%= message %>
  </div>
<% end %>
```

## 🔧 Helper Categories

- **Icons**: `IconsHelper` — Lucide icon rendering, labels and icon buttons.
- **Flash**: `FlashHelper` — flash message timeouts.
- **Navigation**: `ApplicationHelper` — navbar active state and attributes.
- **Learning**: `LearningHelper` — learn and review buttons, recall colors.
- **Realtime**: `RealtimeStreamsHelper` — Turbo stream names and visibility checks.

## 📚 Additional Resources

- [Rails Helpers Guide](https://guides.rubyonrails.org/action_view_overview.html#helpers)
- [Bulma](https://bulma.io/) — CSS framework
- [Lucide Icons](https://lucide.dev/) — icon library
- [Icon System](icon.md) — icon configuration and mappings

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 08:42 AM UTC*
