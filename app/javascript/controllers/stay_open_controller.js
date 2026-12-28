import { Controller } from "@hotwired/stimulus"

// A live refresh would close an open <details> and empty the field being filled in it.
export default class extends Controller {
  keep(event) {
    if (this.element.open) event.preventDefault()
  }

  // Once the form is sent, the next page has its say again.
  close() {
    this.element.open = false
  }
}
