import { Controller } from "@hotwired/stimulus"

// Saves as soon as the checkbox changes. The answer replaces the whole element.
export default class extends Controller {
  static targets = ["form", "checkbox", "loading"]

  toggle() {
    this.formTarget.requestSubmit()
  }

  start() {
    this.loadingTarget.classList.remove("is-hidden")
    this.checkboxTarget.disabled = true
  }

  // Nothing was saved when the request failed, so the checkbox goes back to what it was.
  finish(event) {
    this.loadingTarget.classList.add("is-hidden")
    this.checkboxTarget.disabled = false
    if (!event.detail.success) this.formTarget.reset()
  }
}
