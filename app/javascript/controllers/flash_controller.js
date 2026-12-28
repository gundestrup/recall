import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    timeout: { type: Number, default: 5000 }
  }

  connect() {
    this.scheduleAutoDismiss()
  }

  disconnect() {
    clearTimeout(this.dismissTimer)
    clearTimeout(this.removeTimer)
  }

  close() {
    this.element.classList.add("is-fading")
    this.removeTimer = setTimeout(() => this.element.remove(), 200)
  }

  scheduleAutoDismiss() {
    if (this.timeoutValue <= 0) return

    this.dismissTimer = setTimeout(() => this.close(), this.timeoutValue)
  }
}
