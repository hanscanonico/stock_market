import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { cookie: String, seconds: Number }

  // Back can show a copy of the page from before the bar was closed.
  connect() {
    const [name] = this.cookieValue.split("=")
    if (document.cookie.split("; ").some((cookie) => cookie.startsWith(`${name}=`))) this.element.hidden = true
  }

  close() {
    const secure = location.protocol === "https:" ? "; secure" : ""
    document.cookie = `${this.cookieValue}; path=/; max-age=${this.secondsValue}; samesite=lax${secure}`
    this.element.hidden = true
  }
}
