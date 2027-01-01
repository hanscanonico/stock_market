import { Controller } from "@hotwired/stimulus"

// Loads its frame again from the page's address once the time its content gives has passed, so that a page left open
// or shown again from the history stops saying what is no longer true.
export default class extends Controller {
  static targets = ["until"]
  // A device clock running fast gets the same time back: it asks again later, a bounded number of times.
  static values = { retryAfter: { type: Number, default: 30000 }, tries: { type: Number, default: 20 } }

  untilTargetConnected(element) {
    clearTimeout(this.timer)
    const at = Date.parse(element.dataset.at)
    if (Number.isNaN(at)) return

    if (at !== this.reloadedFor) {
      this.retries = 0
      this.timer = setTimeout(() => this.reload(at), Math.max(0, at - Date.now()))
    } else if (this.retries < this.triesValue) {
      this.retries += 1
      this.timer = setTimeout(() => this.reload(at), this.retryAfterValue * (1 + Math.random()))
    }
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  // Not in the view: Turbo refuses an answer whose frame has the address that it came from.
  reload(at) {
    this.reloadedFor = at
    this.element.src = null
    this.element.src = window.location.href
  }
}
