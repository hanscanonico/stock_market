import { Controller } from "@hotwired/stimulus"

// The headings of a list sort it too: this keeps the form's menu on their order, for the next time the form is sent.
export default class extends Controller {
  static targets = ["menu"]

  choose({ params: { sort } }) {
    this.menuTarget.value = sort
    // Read by scroll_into_view_controller.js: the heading pressed stays under the finger.
    this.element.dataset.keepsPlace = ""
  }

  forget() {
    delete this.element.dataset.keepsPlace
  }
}
