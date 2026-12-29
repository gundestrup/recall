import { Controller } from "@hotwired/stimulus"

const GAP = 6
const HIDE_DELAY = 150

// Shows the aria-label of an icon-only button as a tooltip, on hover and on keyboard focus.
export default class extends Controller {
  disconnect() {
    this.hide()
  }

  show(event) {
    // A tap also focuses and "hovers" the button, but a tooltip would only flash by.
    if (event.pointerType === "touch") return
    if (event.type === "focus" && !this.element.matches(":focus-visible")) return

    clearTimeout(this.hideTimer)
    const text = this.element.getAttribute("aria-label")
    if (this.tooltip || !text) return

    this.tooltip = this.build(text)
    document.body.append(this.tooltip)
    // A popover is drawn above everything, so a scrolling table cannot cut it off.
    this.tooltip.showPopover?.()
    this.position()
    this.listenWhileOpen()
  }

  // Leaves time to move the pointer onto the tooltip, for example to read it with a screen magnifier.
  hideSoon() {
    clearTimeout(this.hideTimer)
    this.hideTimer = setTimeout(() => this.hide(), HIDE_DELAY)
  }

  hide() {
    clearTimeout(this.hideTimer)
    this.openListeners?.abort()
    this.tooltip?.remove()
    this.tooltip = null
  }

  build(text) {
    const tooltip = document.createElement("div")
    tooltip.className = "tooltip"
    tooltip.popover = "manual"
    tooltip.textContent = text
    // Screen readers already read the same text from the button.
    tooltip.setAttribute("aria-hidden", "true")
    tooltip.dataset.turboTemporary = ""
    return tooltip
  }

  // Below the button and centred, but above it or moved sideways where the window ends.
  position() {
    const button = this.element.getBoundingClientRect()
    const { width, height } = this.tooltip.getBoundingClientRect()
    const below = button.bottom + GAP
    const fits = below + height <= window.innerHeight
    const left = button.left + (button.width - width) / 2
    const rightmost = document.documentElement.clientWidth - width - GAP

    this.tooltip.style.top = `${fits ? below : button.top - GAP - height}px`
    this.tooltip.style.left = `${Math.max(GAP, Math.min(left, rightmost))}px`
  }

  listenWhileOpen() {
    this.openListeners = new AbortController()
    const { signal } = this.openListeners

    document.addEventListener("keydown", (event) => { if (event.key === "Escape") this.hide() }, { signal })
    window.addEventListener("scroll", () => this.hide(), { signal, capture: true, passive: true })
    this.tooltip.addEventListener("pointerenter", () => clearTimeout(this.hideTimer), { signal })
    this.tooltip.addEventListener("pointerleave", () => this.hideSoon(), { signal })
  }
}
