import { Controller } from "@hotwired/stimulus"

// A browser can't point at a wrong field inside closed <details>: it would refuse the form without a word.
export default class extends Controller {
  open() {
    this.element.open = true
  }
}
