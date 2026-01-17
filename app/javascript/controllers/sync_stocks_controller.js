import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    syncUrl: String,
    syncSingleUrl: String
  }

  async sync() {
    await fetch(this.syncUrlValue, {
      method: "POST",
      headers: {
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
      }
    })
  }

  async syncSingle(event) {
    const button = event.currentTarget
    const symbol = button.dataset.symbol
    const name = button.dataset.name
    const category = button.dataset.category

    await fetch(this.syncSingleUrlValue, {
      method: "POST",
      headers: {
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({ symbol, name, category })
    })
  }
}

