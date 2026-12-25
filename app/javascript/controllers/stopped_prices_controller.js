import { Controller } from "@hotwired/stimulus"
import { announce } from "announce"

const MOVING = ".live-quote-status:is(.is-live, .is-delayed)"

// Says that the prices have stopped once their requests fail. The next answer writes "Live" again.
export default class extends Controller {
  static values = { word: String, sentence: String }

  tell() {
    const moving = this.element.querySelectorAll(MOVING)
    if (moving.length > 0) announce(this.sentenceValue)

    for (const status of moving) {
      const words = status.querySelector("time") || status
      words.textContent = this.wordValue
      status.classList.remove("is-live", "is-delayed")
      status.classList.add("is-stopped")
    }
  }
}
