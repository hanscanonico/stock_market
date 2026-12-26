import { Controller } from "@hotwired/stimulus"

// Shows the price of the asset chosen in a form.
export default class extends Controller {
  static targets = ["frame"]
  static values = { url: String }

  show({ target }) {
    if (!target.matches("select")) return

    const url = new URL(this.urlValue, window.location.origin)
    url.searchParams.set("asset_id", target.value)
    this.frameTarget.src = url.toString()
  }

  // The levels of the asset chosen before would fill in a price for this one.
  clear() {
    this.frameTarget.replaceChildren()
  }
}
