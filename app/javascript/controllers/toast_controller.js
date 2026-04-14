import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.handleAnimationEnd = () => this.element.remove()
    this.element.addEventListener("animationend", this.handleAnimationEnd)
  }

  disconnect() {
    this.element.removeEventListener("animationend", this.handleAnimationEnd)
  }

  dismiss() {
    this.element.remove()
  }
}
