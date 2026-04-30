import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { key: String }

  connect() {
    if (localStorage.getItem(this.keyValue) === "dismissed") {
      this.element.hidden = true
    }
  }

  dismiss() {
    localStorage.setItem(this.keyValue, "dismissed")
    this.element.hidden = true
  }
}
