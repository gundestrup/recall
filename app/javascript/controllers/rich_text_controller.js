import { Controller } from "@hotwired/stimulus"

// Loads the editor only on pages that have one, because Trix is larger than all other scripts together. Refuses files
// that the server would refuse too.
export default class extends Controller {
  static targets = ["refused"]
  static values = { maxSize: Number, types: Array }

  connect() {
    Promise.all([import("trix"), import("@rails/actiontext")])
      .catch((error) => console.error("The editor could not be loaded", error))
  }

  accept(event) {
    const { type, size } = event.file

    if (!this.typesValue.includes(type) || size > this.maxSizeValue) {
      event.preventDefault()
      this.refusedTarget.hidden = false
      // Several files can be dropped at once: a good one must not hide the message about a bad one.
      this.justRefused = true
      setTimeout(() => { this.justRefused = false })
    } else if (!this.justRefused) {
      this.refusedTarget.hidden = true
    }
  }

  // Trix opens the file picker without saying what it accepts. Saying it also makes iPhones convert HEIC photos to JPEG.
  limitPicker({ target }) {
    if (target.matches?.('body > input[type="file"][hidden]')) target.accept = this.typesValue.join()
  }
}
