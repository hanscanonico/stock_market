import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["menu"]

  connect() {
    this.boundClose = this.close.bind(this)
    this.boundKeydown = this.keydown.bind(this)
    this.close()
  }

  disconnect() {
    document.removeEventListener("click", this.boundClose)
    document.removeEventListener("keydown", this.boundKeydown)
  }

  toggle(event) {
    event.stopPropagation()
    const isHidden = this.menuTarget.hasAttribute("hidden")
    if (isHidden) {
      this.open()
    } else {
      this.close()
    }
  }

  open() {
    this.menuTarget.removeAttribute("hidden")
    this.element.querySelector("[data-action]").setAttribute("aria-expanded", "true")
    document.addEventListener("click", this.boundClose)
    document.addEventListener("keydown", this.boundKeydown)
  }

  close() {
    this.menuTarget.setAttribute("hidden", "")
    const trigger = this.element.querySelector("[data-action]")
    if (trigger) trigger.setAttribute("aria-expanded", "false")
    document.removeEventListener("click", this.boundClose)
    document.removeEventListener("keydown", this.boundKeydown)
  }

  keydown(event) {
    if (event.key !== "Escape") return

    const focusInside = this.element.contains(document.activeElement)
    this.close()
    if (focusInside) this.element.querySelector("[data-action]").focus()
  }
}
