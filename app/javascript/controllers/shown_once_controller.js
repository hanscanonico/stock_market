import { Controller } from "@hotwired/stimulus"
import { announce } from "announce"

export default class extends Controller {
  static values = { shown: Boolean }

  // Turbo's copies of the page keep the mark. data-turbo-temporary would miss the copy made as a frame advances.
  connect() {
    if (this.shownValue) return this.element.remove()

    this.shownValue = true
    // An alert is read as it comes.
    if (!this.element.matches("[role=alert]")) announce(this.element.textContent)
  }
}
