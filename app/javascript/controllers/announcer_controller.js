import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["news", "status"]

  connect() {
    this.opened = true
  }

  // Not what the page opens with, which is read with the rest of it.
  newsTargetConnected(news) {
    if (this.opened) this.statusTarget.textContent = news.textContent
  }
}
