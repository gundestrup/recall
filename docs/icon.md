<!-- Generated from docs/templates/README.icon.md.erb. Edit the template, then run `make update-readmes`. -->

# Icon System

This document describes the icon system used in the recall application.

## 🎨 Icon System Overview

The application uses **Lucide** icons for a consistent, modern visual experience throughout the interface.

## 📚 Icon Library

### Lucide Icons
- **Library**: Lucide Rails gem (version pinned in `Gemfile.lock`)
- **Usage**: All UI icons, navigation, actions, and system elements
- **Style**: Clean, consistent design system

## 🚀 Icon Implementation

### Icon Helper
Located in `app/helpers/icons_helper.rb`

```ruby
# Basic icon usage
<%= lucide_icon('heart') %>

# With size
<%= lucide_icon('heart', size: 'lg') %>

# With custom CSS classes
<%= lucide_icon('heart', class: 'has-text-danger') %>

# In Bulma's icon container (the usual choice in views)
<%= icon_tag(:heart, class: 'is-small has-text-info mr-2') %>

# Icon-only button: the title becomes its aria-label and its tooltip
<%= action_icon_button(:edit, edit_card_path(card), title: 'Edit this card') %>
```

### Icon Configuration
All icons are centrally configured in `config/icons_config.yml` with:
- **Lucide icon name** mapping
- **Semantic names** for easy use
- **Default colors** and styling
- **Tooltips** for accessibility

## 📋 Available Icons

### Action Icons
- `add` - Add new item
- `edit` - Edit item
- `delete` - Delete item
- `save` - Save changes
- `cancel` - Cancel operation
- `export` - Export content
- `import` - Import content
- `move_down` - Move down
- `move_up` - Move up
- `reveal_answer` - Reveal card answer in learning mode
- `show` - View details

### Navigation Icons
- `home` - Go to home
- `search` - Search content
- `back` - Go back
- `forward` - Go forward
- `learn` - Start learning mode
- `corner_down_right` - Corner navigation
- `rss` - RSS feed subscription

### System Icons
- `cards` - Flashcards
- `pile` - Card piles
- `category` - Categories
- `statistics` - View analytics
- `activity` - Background job activity
- `about` - About page
- `account` - User account
- `admin` - Admin user
- `getting_started` - Getting started guide
- `history` - View history

### Status Icons
- `heart` - Healthy status/favorite
- `flame` - Hot or popular content

### Flash Message Icons
- `check_circle` - Success message
- `alert_circle` - Error message
- `alert_triangle` - Warning message
- `info` - Information message
- `x` - Close/dismiss

### Authentication Icons
- `help` - Get help or assistance
- `log_in` - Sign in to your account
- `log_out` - Sign out of your account
- `mail` - Send email or access email features
- `settings` - Access account settings
- `unlock` - Unlock your account

## 🔧 Usage Examples

### In Views
```erb
<!-- Navigation links -->
<%= link_to root_path, class: 'navbar-item' do %>
  <%= lucide_icon('home') %>
  <span>Home</span>
<% end %>

<!-- Action buttons -->
<%= action_icon_button(:delete, category_pile_card_path(category, pile, card), method: :delete) %>

<!-- Learning mode controls -->
<%= link_to learn_category_pile_path(category, pile), class: 'button is-primary' do %>
  <%= icon_label(:learn, 'Start Learning') %>
<% end %>

<!-- Status indicators -->
<%= lucide_icon('flame', class: 'has-text-warning') %>

<!-- Flash message icons -->
<%= lucide_icon('check_circle', class: 'has-text-success') %>
<%= lucide_icon('alert_circle', class: 'has-text-danger') %>
```

### With Conditional Styling
```erb
<!-- Icon with dynamic color -->
<%= lucide_icon('heart', class: healthy ? 'has-text-success' : 'has-text-grey') %>

<!-- Learning mode specific icon -->
<%= lucide_icon('reveal_answer', size: 'lg', class: 'has-text-link') %>
```

## 🎨 Icon Categories

### By Function
- **Actions**: Add, edit, delete, save, cancel, export, import, move_up, move_down, reveal_answer, show
- **Navigation**: Home, search, back, forward, learn, corner_down_right, rss
- **System**: Cards, piles, categories, statistics, activity, about, account, admin, getting_started, history
- **Status**: Heart, flame
- **Flash Messages**: Check_circle, alert_circle, alert_triangle, info, x
- **Authentication**: Log in, log out, settings, help, mail, unlock

### By Color Scheme
- **Primary**: Main actions and navigation
- **Accent**: Special features and highlights
- **Success**: Positive actions and states
- **Error**: Destructive actions and errors
- **Warning**: Cautionary actions and states
- **Info**: Neutral information and help

## 🔍 Finding Icons

### Search by Semantic Name
Use semantic names that describe the action or meaning:
```ruby
<%= lucide_icon('add') %>           # Maps to 'square-plus' in Lucide
<%= lucide_icon('edit') %>          # Maps to 'square-pen' in Lucide
<%= lucide_icon('delete') %>        # Maps to 'trash-2' in Lucide
<%= lucide_icon('reveal_answer') %> # Maps to 'message-circle-question-mark'
<%= lucide_icon('learn') %>         # Maps to 'graduation-cap'
```

### Complete Icon List
See `config/icons_config.yml` for the complete list of available icons and their mappings.

## 🛠️ Custom Icons

### Adding New Icons
1. Add icon to `config/icons_config.yml`
2. Use semantic name and Lucide icon mapping
3. Define colors and tooltip, and add the tooltip text to `tooltips.<name>` in every `config/locales/*.yml`
4. Use in views with semantic name

Example:
```yaml
# In config/icons_config.yml
share:
  lucide: "share-2"
  bg: "info"
  text: "text-info"
  tooltip: "Share this item"
  category: "action"

reveal_answer:
  lucide: "message-circle-question-mark"
  bg: "info"
  text: "text-info"
  tooltip: "Reveal answer"
  category: "action"
```

## 📱 Responsive Icons

### Size Variants
```ruby
<%= lucide_icon('heart', size: 'xs') %>  # Extra small
<%= lucide_icon('heart', size: 'sm') %>  # Small
<%= lucide_icon('heart', size: 'md') %>  # Medium (default)
<%= lucide_icon('heart', size: 'lg') %>  # Large
<%= lucide_icon('heart', size: 'xl') %>  # Extra large
<%= lucide_icon('heart', size: 'xxl') %> # Extra extra large
```

### Responsive Usage
```erb
<!-- Different sizes for different screen sizes -->
<%= lucide_icon('heart', class: 'is-hidden-mobile') %>
```

## ♿ Accessibility

### Best Practices
- **Use semantic names** that describe the action
- **Add tooltips** for icon-only buttons
- **Don't use icons as text replacement**
- **Provide text alternatives** when needed

### Accessible Examples
```erb
<!-- Good: Icon with text -->
<%= link_to cards_path do %>
  <%= lucide_icon('cards') %>
  <span>Cards</span>
<% end %>

<!-- Good: Icon with tooltip -->
<%= action_icon_button(:delete, action_path, title: 'Delete this item', method: :delete) %>

<!-- Avoid: Icon-only without context -->
<%= lucide_icon('heart') %>  <!-- Not accessible -->
```

## 🔧 Troubleshooting

### Common Issues

#### Icon Not Displaying
```ruby
# Check if icon name exists in config
<%= lucide_icon('nonexistent') %>  <!-- Won't work -->

# Use correct semantic name
<%= lucide_icon('heart') %>  <!-- Works -->
```

#### Styling Issues
```ruby
# Use Bulma helpers for styling
<%= lucide_icon('heart', class: 'has-text-danger') %>

# Avoid inline styles
<%= lucide_icon('heart', style: 'color: red') %>  <!-- Not recommended -->
```

#### Size Issues
```ruby
# Use size parameter
<%= lucide_icon('heart', size: 'lg') %>

# Or use configured icon size class
<%= lucide_icon('heart', class: 'icon-size-md') %>
```

## 📚 Additional Resources

### Documentation
- [Lucide Icons](https://lucide.dev/) - Official icon library
- [Lucide Rails](https://github.com/lucide-icons/lucide-rails) - Rails integration
- [Bulma](https://bulma.io/) - Styling framework

### Icon Reference
- [Complete Icon Set](https://lucide.dev/icons/) - All available Lucide icons
- [Design Guidelines](https://lucide.dev/guidelines/) - Usage guidelines

## Related documentation

- [Helper Methods](helpers.md) — the icon and button helpers
- [Stimulus Framework](stimulus.md) — the tooltip controller

---

[Documentation Index](README.md) · *Last updated: December 30, 2026 at 08:49 AM UTC*
