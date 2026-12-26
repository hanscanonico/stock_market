import { Controller } from "@hotwired/stimulus"

// Goes to a field that the page keeps folded.
export default class extends Controller {
  static values = { field: String }

  open() {
    const field = document.getElementById(this.fieldValue)
    field.closest("details").open = true
    const shown = field.tomselect ?? field
    shown.focus()
  }
}
