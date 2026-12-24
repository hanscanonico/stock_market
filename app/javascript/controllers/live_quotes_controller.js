import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

const AFTER_AN_ERROR = 60
const AWAITED = 1
const OUT_OF_SIGHT = 60
const FOLLOWED_FOR = 60 * 60 * 1000

// Asks for the current price while the page is on screen. The server says when to ask again. A price shown in the
// tab's title is followed out of sight too, once a minute for an hour.
export default class extends Controller {
  static targets = ["tabPrice"]
  static values = { url: String }

  // A page can also open out of sight, in another tab.
  connect() {
    this.leftAt = Date.now()
    this.update()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  resume() {
    clearTimeout(this.timer)
    if (this.outOfSight) {
      this.leftAt = Date.now()
      this.askAgainIn(OUT_OF_SIGHT)
    } else {
      this.update()
    }
  }

  // A button of the page chooses what the next answers show.
  follow({ params }) {
    this.urlValue = params.url
    this.resume()
  }

  async update() {
    if (document.documentElement.hasAttribute("data-turbo-preview")) return
    if (!this.outOfSight) this.leftAt = Date.now()
    if (this.outOfSight && !this.followed) return

    const seconds = await this.ask()
    if (!this.element.isConnected || !seconds) return

    this.askAgainIn(this.outOfSight && seconds > AWAITED ? Math.max(seconds, OUT_OF_SIGHT) : seconds)
  }

  askAgainIn(seconds) {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.update(), seconds * 1000)
  }

  // The floating window shows the prices of a page that isn't on screen itself.
  get outOfSight() {
    return document.hidden && !window.documentPictureInPicture?.window
  }

  get followed() {
    return this.hasTabPriceTarget && Date.now() - this.leftAt < FOLLOWED_FOR
  }

  async ask() {
    try {
      const url = this.urlValue
      const response = await fetch(url, { headers: { Accept: "text/vnd.turbo-stream.html" } })
      if (url !== this.urlValue) return
      if (!response.ok) return AFTER_AN_ERROR

      if (this.element.isConnected) Turbo.renderStreamMessage(await response.text())
      return Number(response.headers.get("X-Next-Update"))
    } catch {
      return AFTER_AN_ERROR
    }
  }
}
