import { Controller } from "@hotwired/stimulus"

// The fields that go with each option of a menu. Hidden ones are disabled too, so they don't submit.
export default class extends Controller {
  static targets = ["menu", "fields"]

  connect() {
    this.show()
  }

  show() {
    for (const fields of this.fieldsTargets) {
      const chosen = fields.dataset.option === this.menuTarget.value
      fields.hidden = !chosen
      fields.disabled = !chosen
    }
  }
}
