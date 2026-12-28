import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Lets the owner of a pile reorder its cards by dragging the rows. The rows
// already show the new order when the drop happens, so the controller only
// sends the card ids to piles#sort and reloads, which refreshes the position
// numbers and the cached rows.
export default class extends Controller {
  static values = { url: String }

  start(event) {
    this.row = event.target.closest("tr")
    event.dataTransfer.effectAllowed = "move"
  }

  over(event) {
    const target = event.target.closest("tr")
    if (!this.row || !target || target === this.row) return

    event.preventDefault()
    const middle = target.getBoundingClientRect().top + target.offsetHeight / 2
    event.clientY < middle ? target.before(this.row) : target.after(this.row)
  }

  drop(event) {
    event.preventDefault()
    this.row = null

    const order = [...this.element.querySelectorAll("tr[id^='card_']")].map((row) => row.id.slice(5))
    const token = document.querySelector('meta[name="csrf-token"]')?.content
      ?? document.querySelector('input[name="authenticity_token"]')?.value
      ?? ""
    fetch(this.urlValue, {
      method: "POST",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
        "Accept": "application/json",
        "X-CSRF-Token": token,
      },
      body: order.map((id) => `cardlist[]=${encodeURIComponent(id)}`).join("&"),
    }).then(() => {
      // Also after a refusal, so the page never shows an order that was not saved.
      Turbo.visit(window.location.href, { action: "replace" })
    }).catch((error) => console.error("The card order was not saved", error))
  }
}
