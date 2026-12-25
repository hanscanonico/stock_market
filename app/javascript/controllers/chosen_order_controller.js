import { Controller } from "@hotwired/stimulus"

// The headings of a list sort it too: this keeps the form's menu on their order, for the next time the form is sent.
export default class extends Controller {
  static targets = ["menu"]

  choose({ params: { sort } }) {
    this.menuTarget.value = sort
  }
}
