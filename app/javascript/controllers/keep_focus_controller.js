import { Controller } from "@hotwired/stimulus"

// A frame render replaces the element that had the focus, which then falls back to the page's body.
export default class extends Controller {
  static targets = ["fallback"]

  remember() {
    const focused = document.activeElement
    this.focused = this.element.contains(focused) ? focused : null
  }

  // Not on turbo:frame-render: it comes some 100 ms later, when the visitor may already be typing elsewhere.
  keep({ target, detail }) {
    // The frames inside this one send the event through it.
    if (target !== this.element) return

    const { render } = detail
    detail.render = (...frames) => {
      // Turbo disables a pressed submit button until the answer comes, so the body has the focus by then.
      if (document.activeElement !== document.body) this.remember()
      render(...frames)
      this.restore()
    }
  }

  restore() {
    if (!this.focused) return

    const same = document.getElementById(this.focused.id)
    const element = same && !same.disabled ? same : this.fallbackTargets[0]
    element?.focus({ preventScroll: true })
    if (["text", "number"].includes(element?.type)) {
      // Only a new value sends the caret to the end, and a number has no selection to set.
      element.value = ""
      element.value = this.focused.value
    }
    this.focused = null
  }
}
