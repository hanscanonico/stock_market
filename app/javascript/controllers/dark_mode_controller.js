import { Controller } from "@hotwired/stimulus"

const KEY = "theme"

// shared/_theme.html.erb reads the choice again before each page is painted.
export default class extends Controller {
  static values = { dark: String, light: String }

  connect() {
    this.#show()
  }

  toggle() {
    this.#paint(!this.#dark)
    this.#keep()
  }

  // The choice made in another tab, or since the browser put this page aside.
  follow({ key }) {
    if (key && key !== KEY) return

    try {
      this.#paint(localStorage.getItem(KEY) === "dark")
    } catch {
      // Without storage there is nothing to follow.
    }
  }

  #paint(dark) {
    if (dark) this.#root.dataset.theme = "dark"
    else delete this.#root.dataset.theme

    this.#show()
  }

  #show() {
    this.element.textContent = this.#dark ? this.lightValue : this.darkValue
  }

  #keep() {
    try {
      if (this.#dark) localStorage.setItem(KEY, "dark")
      else localStorage.removeItem(KEY)
    } catch {
      // A browser that refuses its storage keeps the choice until the next full load.
    }
  }

  get #dark() { return this.#root.dataset.theme === "dark" }
  get #root() { return document.documentElement }
}
