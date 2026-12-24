import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  connect() {
    // Back and Forward return to the place the visitor left.
    if (Turbo.navigator.currentVisit?.action === "restore") return

    // Turbo scrolls a page opened by a link to its top right after connect.
    requestAnimationFrame(() => this.element.scrollIntoView({ behavior: "smooth", block: "start" }))
  }
}
