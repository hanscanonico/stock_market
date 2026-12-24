import { Controller } from "@hotwired/stimulus"

// shared/_theme.html.erb reads the choice again before each page is painted.
export default class extends Controller {
  static values = { dark: String, light: String }

  connect() {
    this.#show()
  }

  toggle() {
    if (this.#dark) delete this.#root.dataset.theme
    else this.#root.dataset.theme = "dark"

    this.#show()
    this.#keep()
  }

  #show() {
    this.element.textContent = this.#dark ? this.lightValue : this.darkValue
  }

  #keep() {
    try {
      if (this.#dark) localStorage.setItem("theme", "dark")
      else localStorage.removeItem("theme")
    } catch {
      // A browser that refuses its storage keeps the choice until the next full load.
    }
  }

  get #dark() { return this.#root.dataset.theme === "dark" }
  get #root() { return document.documentElement }
}
