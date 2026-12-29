import { Controller } from "@hotwired/stimulus"

// Searches while the visitor types, shortly after the last key press. The form names the Turbo frame with the results,
// so the text field keeps its focus. Turbo cancels a search that a newer one has overtaken.
export default class extends Controller {
  static targets = ["form", "summary", "status"]
  static values = { delay: { type: Number, default: 300 } }

  disconnect() {
    this.cancel()
  }

  queue() {
    this.cancel()
    this.timer = setTimeout(() => this.formTarget.requestSubmit(), this.delayValue)
  }

  // Enter and the button search at once, so the waiting search is not needed.
  cancel() {
    clearTimeout(this.timer)
  }

  // The page does not reload, so a screen reader must be told what was found.
  announce() {
    this.statusTarget.textContent = this.summaryTarget.textContent
  }

  // An answer without results, such as "too many requests", is shown as a page of its own.
  showPage(event) {
    event.preventDefault()
    event.detail.visit(event.detail.response)
  }
}
