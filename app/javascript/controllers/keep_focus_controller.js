import { Controller } from "@hotwired/stimulus"

// A frame render replaces the element that had the focus, which then falls back to the page's body.
export default class extends Controller {
  static targets = ["fallback"]

  // Not on turbo:frame-render: it comes some 100 ms later, when the visitor may already be typing elsewhere.
  keep({ target, detail }) {
    // The frames inside this one send the event through it.
    if (target !== this.element) return

    const { render } = detail
    detail.render = (...frames) => {
      const focused = document.activeElement
      render(...frames)
      if (!focused.isConnected) this.restore(focused)
    }
  }

  restore(focused) {
    const same = document.getElementById(focused.id)
    same?.focus({ preventScroll: true })
    // Disabled or folded, it doesn't take the focus.
    if (!same || document.activeElement !== same) {
      this.fallbackTargets[0]?.focus({ preventScroll: true })
    } else if (["text", "number"].includes(same.type)) {
      // Only a new value sends the caret to the end, and a number has no selection to set.
      same.value = ""
      same.value = focused.value
    }
  }
}
