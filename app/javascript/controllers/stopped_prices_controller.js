import { Controller } from "@hotwired/stimulus"

const MOVING = ".live-quote-status:is(.is-live, .is-delayed)"

// Says that the prices have stopped once their requests fail. The next answer writes "Live" again.
export default class extends Controller {
  static values = { word: String }

  tell() {
    for (const status of this.element.querySelectorAll(MOVING)) {
      const words = status.querySelector("time") || status
      words.textContent = this.wordValue
      status.classList.remove("is-live", "is-delayed")
      status.classList.add("is-stopped")
    }
  }
}
