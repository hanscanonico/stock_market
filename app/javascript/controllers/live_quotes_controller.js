import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

const AFTER_AN_ERROR = 60

// Asks for the current price while the page is on screen. The server says when to ask again.
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.update()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  resume() {
    clearTimeout(this.timer)
    this.update()
  }

  async update() {
    if (document.hidden || document.documentElement.hasAttribute("data-turbo-preview")) return

    const seconds = await this.ask()
    if (this.element.isConnected && seconds > 0) {
      clearTimeout(this.timer)
      this.timer = setTimeout(() => this.update(), seconds * 1000)
    }
  }

  async ask() {
    try {
      const response = await fetch(this.urlValue, { headers: { Accept: "text/vnd.turbo-stream.html" } })
      if (!response.ok) return AFTER_AN_ERROR

      if (this.element.isConnected) Turbo.renderStreamMessage(await response.text())
      return Number(response.headers.get("X-Next-Update"))
    } catch {
      return AFTER_AN_ERROR
    }
  }
}
