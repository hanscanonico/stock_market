import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["toggle"]
  static classes = ["open"]

  connect() {
    this.close()
  }

  get isOpen() {
    return this.element.classList.contains(this.openClass)
  }

  toggle() {
    this.setOpen(!this.isOpen)
  }

  close() {
    this.setOpen(false)
  }

  dismiss() {
    if (!this.isOpen) return

    this.close()
    this.toggleTarget.focus()
  }

  closeOutside(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  setOpen(open) {
    this.element.classList.toggle(this.openClass, open)
    this.toggleTarget.setAttribute("aria-expanded", String(open))
  }
}
