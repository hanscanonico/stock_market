import { Controller } from "@hotwired/stimulus"

// Shows in a frame what the form amounts to so far.
export default class extends Controller {
  static targets = ["frame"]
  static values = { url: String, leftOut: Array, delay: { type: Number, default: 300 } }

  connect() {
    this.shown = this.#address()
  }

  disconnect() {
    clearTimeout(this.timeout)
  }

  refresh() {
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => this.#show(), this.delayValue)
  }

  // Asked again at the next change, even back to the same values.
  clear() {
    this.shown = null
    this.frameTarget.replaceChildren()
  }

  #show() {
    const address = this.#address()
    if (address === this.shown) return

    this.shown = address
    this.frameTarget.src = address
  }

  #address() {
    const fields = new FormData(this.element)
    this.leftOutValue.forEach((name) => fields.delete(name))
    return `${this.urlValue}?${new URLSearchParams(fields)}`
  }
}
