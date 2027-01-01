import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  connect() {
    // Back and Forward return to the place the visitor left.
    if (Turbo.navigator.currentVisit?.action === "restore") return

    const keeper = this.element.closest("[data-keeps-place]")
    if (keeper) {
      delete keeper.dataset.keepsPlace
      return
    }

    // Turbo scrolls a page opened by a link to its top right after connect.
    requestAnimationFrame(() => {
      const { top } = this.element.getBoundingClientRect()
      const underTheBar = parseFloat(getComputedStyle(this.element).scrollMarginTop)
      const inSight = top >= underTheBar && top < window.innerHeight / 2
      if (inSight) return

      const { matches: still } = window.matchMedia("(prefers-reduced-motion: reduce)")
      this.element.scrollIntoView({ behavior: still ? "instant" : "smooth", block: "start" })
    })
  }
}
