<!-- Generated from docs/templates/README.stimulus.md.erb. Edit the template, then run `make update-readmes`. -->

# Stimulus JavaScript Framework

This document describes the Stimulus controllers in the recall application.

## 🎯 Stimulus Overview

Stimulus adds small client-side behaviors to Rails-rendered HTML. Importmap pins `@hotwired/stimulus` and `@hotwired/turbo-rails`; `app/javascript/controllers/index.js` eager-loads every controller from `app/javascript/controllers/`.

## 📚 File Structure

```
app/javascript/
├── application.js          # Turbo and Stimulus
└── controllers/
    ├── application.js      # Stimulus application instance
    ├── card_reveal_controller.js
    ├── card_sort_controller.js
    ├── dark_mode_controller.js
    ├── dropdown_controller.js
    ├── flash_controller.js
    ├── index.js            # eagerLoadControllersFrom("controllers", application)
    ├── keyboard_navigation_controller.js
    ├── live_search_controller.js
    ├── publish_toggle_controller.js
    ├── rich_text_controller.js
    └── tooltip_controller.js
```

### Application Controller

`app/javascript/controllers/application.js`:

```javascript
import { Application } from "@hotwired/stimulus"

const application = Application.start()
application.debug = false
window.Stimulus = application

export { application }
```

## 📋 Available Controllers

### CardSortController

Reorders the cards of a pile by dragging their rows (owner only). The rows get `draggable="true"` from the `cards/_card_row` partial when the visitor may update the pile; after a drop the controller posts the card ids in their new order to `piles#sort` and reloads with `Turbo.visit` so the position numbers and cached rows match.

- **Values**: `url` (the `sort_category_pile_path` of the pile)
- **Actions**: `start`, `over`, `drop` (native `dragstart`, `dragover`, `drop` events on the `<tbody>`)

```erb
<tbody data-controller="card-sort"
       data-card-sort-url-value="/categories/medicine/piles/basics/sort"
       data-action="dragstart->card-sort#start dragover->card-sort#over drop->card-sort#drop">
  <tr id="card_1" draggable="true">...</tr>
</tbody>
```

### CardRevealController

Reveals or hides a card answer with a button or the `ArrowDown` hotkey. Once the answer is shown, the number keys press the rating buttons.

- **Targets**: `question`, `answer` (one or more), `rating` (buttons, in the order of the number keys)
- **Values**: `revealed` (Boolean, default `false`), `hotkey` (String, default `"ArrowDown"`)
- **Actions**: `toggle`, `show`, `hide`, `handleKeydown` (needed for the keys)

```erb
<div data-controller="card-reveal" data-card-reveal-hotkey-value="ArrowDown"
     data-action="keydown@document->card-reveal#handleKeydown">
  <div data-card-reveal-target="question">Card question</div>
  <div data-card-reveal-target="answer" class="is-hidden">Card answer</div>
  <button data-action="click->card-reveal#toggle">Reveal answer</button>
</div>
```

### DarkModeController

Switches Bulma's light and dark themes and persists the choice in `localStorage` (`theme`).

- **Actions**: `toggle`
- **DOM effect**: sets `data-theme` on the page's `html` element; `application.scss` shows the matching icon

`app/javascript/theme.js` applies the saved choice, or `prefers-color-scheme` without one, when a page loads. The layout loads it as a blocking script before the stylesheets, so dark pages don't flash light. Don't make it a module or `defer` it.

```erb
<button data-controller="dark-mode" data-action="dark-mode#toggle">
  <%= icon_tag(:sun, class: "theme-icon-dark") %>
  <%= icon_tag(:moon, class: "theme-icon-light") %>
</button>
```

### DropdownController

Toggles Bulma navbar and dropdown menus and closes them on an outside click or Escape.

- **Targets**: `button`, `menu`
- **Actions**: `toggle`, `close`, `closeOnOutsideClick`, `closeOnEscape`
- **DOM effect**: toggles `is-active` on the menu and updates `aria-expanded` on the button

```erb
<div data-controller="dropdown"
     data-action="click@document->dropdown#closeOnOutsideClick keydown.esc@document->dropdown#closeOnEscape">
  <button data-dropdown-target="button" data-action="click->dropdown#toggle" aria-expanded="false">
    Menu
  </button>
  <div data-dropdown-target="menu" class="dropdown-menu">
    <!-- menu items -->
  </div>
</div>
```

### FlashController

Auto-dismisses flash messages after a timeout.

- **Values**: `timeout` (Number, default `5000`; `0` disables auto-dismiss)
- **Actions**: `close`
- **DOM effect**: adds `is-fading`, then removes the element after 200 ms

```erb
<div data-controller="flash" data-flash-timeout-value="5000">
  <div class="notification">
    Flash message
    <button data-action="click->flash#close">Close</button>
  </div>
</div>
```

### KeyboardNavigationController

Navigates to URLs with the arrow keys using `Turbo.visit`.

- **Values**: `upUrl`, `downUrl`, `leftUrl`, `rightUrl`
- **Actions**: `handleKeydown`
- **Keys**: ArrowUp, ArrowDown, ArrowLeft, ArrowRight

```erb
<div data-controller="keyboard-navigation"
     data-action="keydown@document->keyboard-navigation#handleKeydown"
     data-keyboard-navigation-up-url-value="/categories/medicine/piles/previous"
     data-keyboard-navigation-down-url-value="/categories/medicine/piles/next">
  ...
</div>
```

### LiveSearchController

Searches while the visitor types on the search page, 300 ms after the last key press. The form sends its answer to the
Turbo frame `search_results`, so only the results change: the text field keeps its focus, and the address follows the
search. Enter and the button search at once. Without JavaScript the form works as an ordinary form.

- **Targets**: `form`, `summary` (the heading that tells what was found), `status` (read aloud by screen readers)
- **Values**: `delay` (Number, default `300`)
- **Actions**: `queue`, `cancel`, `announce`, `showPage` (shows an answer without the frame, such as "too many requests", as a page)

```erb
<div data-controller="live-search"
     data-action="turbo:frame-load->live-search#announce turbo:frame-missing->live-search#showPage">
  <%= form_with url: search_index_path, method: :get,
        data: { live_search_target: "form", turbo_frame: "search_results", turbo_action: "replace",
                action: "input->live-search#queue submit->live-search#cancel" } do %>
    <%= search_field_tag :search, params[:search] %>
  <% end %>
  <p class="is-sr-only" role="status" data-live-search-target="status"></p>
  <%= turbo_frame_tag "search_results", target: "_top" do %>
    <h2 data-live-search-target="summary">2 results</h2>
  <% end %>
</div>
```

### PublishToggleController

Submits the publish form when the checkbox changes and shows a loading state while the request runs. If the request fails, the checkbox goes back.

- **Targets**: `form`, `checkbox`, `loading`
- **Actions**: `toggle` (requests submit), `start`, `finish`

```erb
<div data-controller="publish-toggle">
  <%= form_with model: card, data: { publish_toggle_target: "form" } do |form| %>
    <%= form.check_box :published,
          data: { publish_toggle_target: "checkbox", action: "change->publish-toggle#toggle" } %>
    <span data-publish-toggle-target="loading" class="is-hidden">Saving…</span>
  <% end %>
</div>
```

### RichTextController

Loads Trix and Action Text on the pages that have an editor, because they are larger than all other scripts together. It
also refuses files that the server would refuse, and tells why.

- **Targets**: `refused` (the message, hidden until it is needed)
- **Values**: `types` (Array), `maxSize` (Number, bytes); both come from `config/initializers/active_storage.rb`
- **Actions**: `accept` (for `trix-file-accept`), `limitPicker` (makes the file window offer pictures only)

Put the editors of a card in `cards/_editors.html.erb`, which sets all of this:

```erb
<%= render layout: "cards/editors" do %>
  <%= form.rich_text_area :front %>
<% end %>
```

### TooltipController

Shows the `aria-label` of an icon-only button as a tooltip on hover and keyboard focus. Escape, scrolling or a click hides it. It does not open on touch screens.

- **Actions**: `show`, `hideSoon`, `hide`

`action_icon_button` includes it. For other icon-only buttons, use `tooltip_data` and do not add a `title`, because the browser would show a second tooltip:

```erb
<%= tag.button aria: { label: "Close" }, data: tooltip_data(action: "flash#close") %>
```

## 🛠️ Troubleshooting

- **Controller not connecting**: the `data-controller` name must match the file name (`card-reveal` ↔ `card_reveal_controller.js`).
- **Targets not found**: target attributes must match `static targets` (`data-card-reveal-target="answer"`).
- **Values not working**: define the value in `static values` and use the matching `data-<controller>-<value>-value` attribute.
- **Global key handlers**: `card-reveal` and `keyboard-navigation` listen on `document` and remove their listeners in `disconnect()`.

## 📚 Additional Resources

- [Stimulus Official Guide](https://stimulus.hotwired.dev/)
- [Stimulus Reference](https://stimulus.hotwired.dev/reference)
- [Rails Integration](https://guides.rubyonrails.org/working_with_javascript_in_rails.html)
- [Turbo](https://turbo.hotwired.dev/)

## Related documentation

- [Icon System](icon.md) — icon-only buttons and tooltips
- [Helper Methods](helpers.md)

---

[Documentation Index](README.md) · *Last updated: December 29, 2026 at 05:03 PM UTC*
