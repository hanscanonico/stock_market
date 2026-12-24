import { Controller } from "@hotwired/stimulus"

// The menus of the bar, one open at a time. Each button names its own in aria-controls.
export default class extends Controller {
  static targets = ["toggle"]
  static classes = ["open"]

  connect() {
    this.close()
  }

  toggle({ currentTarget }) {
    const open = currentTarget !== this.openToggle
    this.close()
    this.setOpen(currentTarget, open)
  }

  close() {
    this.toggleTargets.forEach((toggle) => this.setOpen(toggle, false))
  }

  dismiss() {
    const toggle = this.openToggle
    if (!toggle) return

    this.close()
    toggle.focus()
  }

  closeOutside({ target }) {
    const toggle = this.openToggle
    if (toggle && ![toggle, this.menuOf(toggle)].some((part) => part.contains(target))) this.close()
  }

  get openToggle() {
    return this.toggleTargets.find((toggle) => toggle.getAttribute("aria-expanded") === "true")
  }

  menuOf(toggle) {
    return document.getElementById(toggle.getAttribute("aria-controls"))
  }

  setOpen(toggle, open) {
    toggle.setAttribute("aria-expanded", String(open))
    this.menuOf(toggle).classList.toggle(this.openClass, open)
  }
}
