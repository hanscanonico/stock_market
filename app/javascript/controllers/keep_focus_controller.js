import { Controller } from "@hotwired/stimulus"

// A frame render replaces the element that had the focus, which then falls back to the page's body.
export default class extends Controller {
  static targets = ["fallback"]

  // Turbo disables a pressed submit button until the answer comes, so the body has the focus by then.
  remember() {
    const focused = document.activeElement
    if (focused !== document.body) this.focused = this.element.contains(focused) ? focused : null
  }

  // Not on turbo:frame-render: it comes some 100 ms later, when the visitor may already be typing elsewhere.
  keep({ detail }) {
    const { render } = detail
    detail.render = (...frames) => {
      this.remember()
      render(...frames)
      this.restore()
    }
  }

  restore() {
    if (!this.focused) return

    const element = document.getElementById(this.focused.id) ?? this.fallbackTargets[0]
    element?.focus({ preventScroll: true })
    if (element?.type === "text") {
      element.value = this.focused.value
      element.setSelectionRange(element.value.length, element.value.length)
    }
    this.focused = null
  }
}
