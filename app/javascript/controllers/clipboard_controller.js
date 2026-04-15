import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  copy() {
    navigator.clipboard.writeText(window.location.href).then(() => {
      const original = this.element.textContent
      this.element.textContent = this.element.dataset.clipboardCopiedLabel
      setTimeout(() => { this.element.textContent = original }, 2000)
    })
  }
}
