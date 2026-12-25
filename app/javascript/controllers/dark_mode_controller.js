import { Controller } from "@hotwired/stimulus"

const KEY = "theme"
const CONTRAST_THEME = matchMedia("(forced-colors: active)")
const DARK_SYSTEM = matchMedia("(prefers-color-scheme: dark)")

// shared/_theme.html.erb reads the choice again before each page is painted.
export default class extends Controller {
  static values = { dark: String, light: String }

  connect() {
    this.#show()
    this.system = new AbortController()
    for (const query of [CONTRAST_THEME, DARK_SYSTEM]) {
      query.addEventListener("change", (event) => this.follow(event), { signal: this.system.signal })
    }
  }

  disconnect() {
    this.system.abort()
  }

  toggle() {
    this.#paint(!this.#dark)
    this.#keep()
  }

  // The choice made in another tab, by the system, or since the browser put this page aside.
  follow({ key }) {
    if (key && key !== KEY) return

    try {
      this.#paint(CONTRAST_THEME.matches ? DARK_SYSTEM.matches : localStorage.getItem(KEY) === "dark")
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
