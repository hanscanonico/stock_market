import { Controller } from "@hotwired/stimulus"

export const KEY = "live_prices"

// The choice, only once the browser has refused to keep it: it then holds until the page is loaded again.
let unkept = null

export function pricesPaused() {
  if (unkept !== null) return unkept

  try {
    return localStorage.getItem(KEY) === "paused"
  } catch {
    return false
  }
}

function keep(choice) {
  try {
    if (choice) localStorage.setItem(KEY, "paused")
    else localStorage.removeItem(KEY)
    unkept = null
  } catch {
    unkept = choice
  }
}

export default class extends Controller {
  static values = { pause: String, resume: String }

  connect() {
    this.show()
  }

  toggle() {
    keep(!pricesPaused())
    this.dispatch("change", { target: window })
  }

  show() {
    this.element.textContent = pricesPaused() ? this.resumeValue : this.pauseValue
  }
}
