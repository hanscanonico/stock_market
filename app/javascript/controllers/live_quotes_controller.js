import { Controller } from "@hotwired/stimulus"
import { KEY, pricesPaused } from "controllers/live_pause_controller"

const AFTER_A_FIRST_ERROR = 10
const AFTER_AN_ERROR = 60
const AWAITED = 1
const OUT_OF_SIGHT = 60
const FOLLOWED_FOR = 60 * 60 * 1000

// Asks for the current price while the page is on screen. The server says when to ask again. A price shown in the
// tab's title is followed out of sight too, once a minute for an hour. Paused, a page asks until it has its price.
export default class extends Controller {
  static targets = ["tabPrice", "shared"]
  static values = { url: String, currency: String }

  // A page can also open out of sight, in another tab.
  connect() {
    this.leftAt = Date.now()
    this.failures = 0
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

  // With what the headers of the lists say of their prices, for the rows that leave it out.
  get address() {
    const address = new URL(this.urlValue, window.location.href)
    if (this.currencyValue) address.searchParams.set("currency", this.currencyValue)
    for (const { id, value } of this.sharedTargets) address.searchParams.set(`shared[${id}]`, value)
    return address.href
  }

  // The newest request counts: the answer to an older one would say "Live" again after it has failed.
  async ask() {
    this.request?.abort()
    const { signal } = (this.request = new AbortController())
    try {
      const url = this.address
      const paused = pricesPaused()
      const headers = { Accept: "text/vnd.turbo-stream.html", ...(paused && { "X-Prices-Paused": "1" }) }
      const response = await fetch(url, { headers, signal })
      if (url !== this.address || paused !== pricesPaused()) return
      if (!response.ok) return this.failed()

      this.failures = 0
      // Turbo.renderStreamMessage would also put the focus back where it was a frame before, even on a field that the
      // visitor has just left: https://github.com/hotwired/turbo/pull/1574
      if (this.element.isConnected) document.documentElement.insertAdjacentHTML("beforeend", await response.text())
      const seconds = Number(response.headers.get("X-Next-Update"))
      this.lastAnswered = seconds === 0
      return seconds
    } catch {
      return signal.aborted ? undefined : this.failed()
    }
  }

  // A deploy makes one request fail. After a second one, or without a network, the prices on screen are old.
  failed() {
    this.failures += 1
    const lasting = this.failures > 1 || !navigator.onLine
    if (lasting) this.dispatch("stopped", { bubbles: false })
    return lasting ? AFTER_AN_ERROR : AFTER_A_FIRST_ERROR
  }
}
