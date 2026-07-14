import { Controller } from "@hotwired/stimulus"
// The UMD bundle self-registers window.TomSelect and exports no default.
import "tom-select"

export default class extends Controller {
  connect() {
    this.tomSelect = new window.TomSelect(this.element, {
      create: false,
      allowEmptyOption: true,
      maxOptions: null
    })
  }

  disconnect() {
    this.tomSelect?.destroy()
  }
}
