import { Controller } from "@hotwired/stimulus"

// Switches Bulma's light and dark themes and persists the user's choice.
// theme.js applies the choice on page load.
export default class extends Controller {
  toggle() {
    const html = document.documentElement
    const theme = html.dataset.theme === "dark" ? "light" : "dark"
    html.dataset.theme = theme
    localStorage.setItem("theme", theme)
  }
}
