import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Updates the fields of a frame instead of replacing them, so the one in use keeps the focus.
export default class extends Controller {
  typing() {
    this.unsent = true
  }

  changed() {
    this.unsent = false
  }

  // Half-typed text stays; a value the server had to correct is shown corrected.
  update({ detail }) {
    detail.render = (frame, answer) => Turbo.morphChildren(frame, answer, { ignoreActiveValue: this.unsent })
  }
}
