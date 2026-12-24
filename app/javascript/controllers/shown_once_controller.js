import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { shown: Boolean }

  // Turbo's copies of the page keep the mark. data-turbo-temporary would miss the copy made as a frame advances.
  connect() {
    if (this.shownValue) this.element.remove()
    else this.shownValue = true
  }
}
