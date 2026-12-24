import { Controller } from "@hotwired/stimulus"

const KEPT_FOR = 3 * 60 * 1000

// While the page is out of sight, its tab gives the price instead of the title, as long as the price is refreshed.
export default class extends Controller {
  static values = { text: String, refreshedAt: Number }

  connect() {
    this.pageTitle = document.title
    this.swap()
  }

  disconnect() {
    this.restore()
  }

  swap() {
    if (!document.hidden) return this.restore()

    document.title = this.textValue
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.restore(), KEPT_FOR)
  }

  // Each refresh starts the time over, even one that brings the same price. The first call comes before connect.
  refreshedAtValueChanged() {
    if (this.pageTitle) this.swap()
  }

  // Leaving the page has already given the document its next title.
  restore() {
    clearTimeout(this.timer)
    if (document.title === this.textValue) document.title = this.pageTitle
  }
}
