import { Controller } from "@hotwired/stimulus"

// Shows in a frame what the form amounts to so far.
export default class extends Controller {
  static targets = ["frame"]
  static values = { url: String, delay: { type: Number, default: 300 } }

  disconnect() {
    clearTimeout(this.timeout)
  }

  refresh() {
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => this.#show(), this.delayValue)
  }

  #show() {
    const fields = new FormData(this.element)
    fields.delete("authenticity_token")
    this.frameTarget.src = `${this.urlValue}?${new URLSearchParams(fields)}`
  }
}
