import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Generic keyboard navigation handler driven by Arrow key URLs. The element needs
// data-action="keydown@document->keyboard-navigation#handleKeydown".
export default class extends Controller {
  static values = {
    upUrl: String,
    downUrl: String,
    leftUrl: String,
    rightUrl: String
  }

  handleKeydown(event) {
    if (event.defaultPrevented || event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return
    // Leaving the page while someone is typing would discard what they wrote.
    if (event.target.closest?.("input, textarea, select, [contenteditable], trix-editor")) return

    switch (event.key) {
      case "ArrowUp":
        this.visit(this.upUrlValue)
        break
      case "ArrowDown":
        this.visit(this.downUrlValue)
        break
      case "ArrowLeft":
        this.visit(this.leftUrlValue)
        break
      case "ArrowRight":
        this.visit(this.rightUrlValue)
        break
      default:
        break
    }
  }

  visit(url) {
    if (!url) return
    Turbo.visit(url)
  }
}
