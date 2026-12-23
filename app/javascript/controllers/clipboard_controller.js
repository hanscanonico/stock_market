import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { label: String, copiedLabel: String }

  // Turbo can bring back a copy of the page made while the button said "Copied!".
  connect() {
    this.reset()
  }

  copy() {
    navigator.clipboard.writeText(window.location.href).then(() => {
      this.element.textContent = this.copiedLabelValue
      setTimeout(() => this.reset(), 2000)
    })
  }

  reset() {
    this.element.textContent = this.labelValue
  }
}
