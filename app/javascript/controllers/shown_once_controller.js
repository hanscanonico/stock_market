import { Controller } from "@hotwired/stimulus"
import { announce } from "announce"

export default class extends Controller {
  static values = { shown: Boolean }

  // Turbo's copies of the page keep the mark. data-turbo-temporary would miss the copy made as a frame advances.
  connect() {
    if (this.shownValue) return this.element.remove()

    this.shownValue = true
    // Screen readers don't read a message that a frame brings with its text.
    if (this.element.closest("turbo-frame")) announce(this.element.textContent)
  }
}
