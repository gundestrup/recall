import { Controller } from "@hotwired/stimulus"

// Toggles Bulma navbar and dropdown menus. The element needs
// data-action="click@document->dropdown#closeOnOutsideClick keydown.esc@document->dropdown#closeOnEscape".
export default class extends Controller {
  static targets = ["button", "menu"]

  toggle(event) {
    event.preventDefault()
    event.stopPropagation()

    this.menuTarget.classList.toggle("is-active")
    this.updateExpandedState()
  }

  close() {
    if (!this.hasMenuTarget) return

    this.menuTarget.classList.remove("is-active")
    this.updateExpandedState()
  }

  closeOnOutsideClick(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  // Hiding the menu would lose the focus of a link in it, so the focus goes back to the button.
  closeOnEscape() {
    if (!this.menuTarget.classList.contains("is-active")) return

    const focusInMenu = this.menuTarget.contains(document.activeElement)
    this.close()
    if (focusInMenu) this.buttonTarget.focus()
  }

  updateExpandedState() {
    if (!this.hasButtonTarget || !this.hasMenuTarget) return

    const expanded = this.menuTarget.classList.contains("is-active")
    this.buttonTarget.setAttribute("aria-expanded", expanded)
  }
}
