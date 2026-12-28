import { Controller } from "@hotwired/stimulus"

const PAUSE = 2000
const TIMES = 30

// Loads its frame from the page's address every two seconds, for a minute, while the frame still says to wait.
export default class extends Controller {
  static targets = ["wait"]

  connect() {
    this.times = 0
    this.later()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  later() {
    if (!this.hasWaitTarget || this.times === TIMES) return

    this.times += 1
    this.timer = setTimeout(() => this.look(), PAUSE)
  }

  // Not in the view: Turbo refuses an answer whose frame has the address that it came from.
  look() {
    this.element.src = null
    this.element.src = window.location.href
  }
}
