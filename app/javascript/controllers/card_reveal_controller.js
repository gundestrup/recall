import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["question", "answer", "rating"]
  static values = {
    revealed: { type: Boolean, default: false },
    hotkey: { type: String, default: "ArrowDown" }
  }

  connect() {
    this.updateVisibility()
  }

  toggle() {
    this.revealedValue = !this.revealedValue
  }

  show() {
    this.revealedValue = true
  }

  hide() {
    this.revealedValue = false
  }

  handleKeydown(event) {
    if (event.key === this.hotkeyValue) {
      this.show()
    } else {
      this.rate(event)
    }
  }

  // The number keys press the rating buttons, but only once the answer is shown and never while typing in a field.
  rate(event) {
    if (!this.revealedValue || event.repeat || event.metaKey || event.ctrlKey || event.altKey) return
    if (event.target.closest?.("input, textarea, select, [contenteditable], trix-editor")) return

    if (/^[1-9]$/.test(event.key)) this.ratingTargets[Number(event.key) - 1]?.click()
  }

  revealedValueChanged() {
    this.updateVisibility()
  }

  updateVisibility() {
    if (this.hasQuestionTarget) {
      this.questionTarget.classList.toggle("is-hidden", this.revealedValue)
    }

    this.answerTargets.forEach((answer) => answer.classList.toggle("is-hidden", !this.revealedValue))
  }
}
