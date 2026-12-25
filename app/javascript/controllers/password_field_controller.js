import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["field", "status"]
  static values = { shown: String, hidden: String }

  toggle() {
    const shown = this.fieldTarget.type === "password"
    this.fieldTarget.type = shown ? "text" : "password"
    this.statusTarget.textContent = shown ? this.shownValue : this.hiddenValue
  }

  // Browsers remember what is sent from a text field, and Turbo empties only password fields in its copy of the page.
  hide() {
    this.fieldTarget.type = "password"
    this.statusTarget.textContent = ""
  }
}
