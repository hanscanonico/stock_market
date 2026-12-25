import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["field", "status"]
  static values = { shown: String, hidden: String }

  toggle() {
    const shown = this.fieldTarget.type === "password"
    this.fieldTarget.type = shown ? "text" : "password"
    this.statusTarget.textContent = shown ? this.shownValue : this.hiddenValue
  }

  // Browsers remember what is sent from a text field, and a page found again with Back would still show it.
  hide() {
    this.fieldTarget.type = "password"
    this.statusTarget.textContent = ""
  }
}
