import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { KEY, pricesPaused } from "controllers/live_pause_controller"

const AFTER_AN_ERROR = 60
const AWAITED = 1
const OUT_OF_SIGHT = 60
const FOLLOWED_FOR = 60 * 60 * 1000

// Asks for the current price while the page is on screen. The server says when to ask again. A price shown in the
// tab's title is followed out of sight too, once a minute for an hour. Paused, a page asks until it has its price.
export default class extends Controller {
  static targets = ["tabPrice"]
  static values = { url: String, currency: String }

  // A page can also open out of sight, in another tab.
  connect() {
    this.leftAt = Date.now()
    this.update()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  // Another tab can have changed what the browser keeps for the site.
  resume({ key } = {}) {
    if (key && key !== KEY) return

    clearTimeout(this.timer)
    if (document.hidden) {
      this.leftAt = Date.now()
      this.askAgainIn(OUT_OF_SIGHT)
    } else {
      this.update()
    }
  }

  // A button of the page chooses what the next answers show.
  follow({ params }) {
    this.urlValue = params.url
    this.askAfresh()
  }

  convertTo(currency) {
    if (currency === this.currencyValue) return

    this.currencyValue = currency
    this.askAfresh()
  }

  askAfresh() {
    this.lastAnswered = false
    this.resume()
  }

  async update() {
    if (document.documentElement.hasAttribute("data-turbo-preview")) return
    if (document.hidden && !this.followed) return
    if (pricesPaused() && this.lastAnswered) return

    const seconds = await this.ask()
    if (!this.element.isConnected || !seconds) return

    this.askAgainIn(document.hidden && seconds > AWAITED ? Math.max(seconds, OUT_OF_SIGHT) : seconds)
  }

  askAgainIn(seconds) {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.update(), seconds * 1000)
  }

  get followed() {
    return this.hasTabPriceTarget && Date.now() - this.leftAt < FOLLOWED_FOR
  }

  get address() {
    const address = new URL(this.urlValue, window.location.href)
    if (this.currencyValue) address.searchParams.set("currency", this.currencyValue)
    return address.href
  }

  async ask() {
    try {
      const url = this.address
      const paused = pricesPaused()
      const headers = { Accept: "text/vnd.turbo-stream.html", ...(paused && { "X-Prices-Paused": "1" }) }
      const response = await fetch(url, { headers })
      if (url !== this.address || paused !== pricesPaused()) return
      if (!response.ok) return AFTER_AN_ERROR

      if (this.element.isConnected) Turbo.renderStreamMessage(await response.text())
      const seconds = Number(response.headers.get("X-Next-Update"))
      this.lastAnswered = seconds === 0
      return seconds
    } catch {
      return AFTER_AN_ERROR
    }
  }
}
