import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input"]

  setPreset(event) {
    this.inputTarget.value = event.params.value
    this.element.querySelectorAll("button.amount-btn").forEach(btn => btn.classList.remove("active"))
    event.currentTarget.classList.add("active")
  }

  clearPresets() {
    this.element.querySelectorAll("button.amount-btn").forEach(btn => btn.classList.remove("active"))
  }
}
