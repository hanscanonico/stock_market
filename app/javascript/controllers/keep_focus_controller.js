import { Controller } from "@hotwired/stimulus"

// A frame render replaces the element that had the focus, which then falls back to the page's body.
export default class extends Controller {
  static targets = ["fallback"]

  // Turbo disables a pressed submit button until the answer comes, so the body has the focus by then.
  remember() {
    const focused = document.activeElement
    if (focused !== document.body) this.focused = this.element.contains(focused) ? focused : null
  }

  restore() {
    if (!this.focused) return

    const element = document.getElementById(this.focused.id) ?? this.fallbackTargets[0]
    this.focused = null
    element?.focus({ preventScroll: true })
    if (element?.type === "text") element.setSelectionRange(element.value.length, element.value.length)
  }
}
