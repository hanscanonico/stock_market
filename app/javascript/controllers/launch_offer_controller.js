import { Controller } from "@hotwired/stimulus"

const THIRTY_DAYS = 30 * 24 * 60 * 60

export default class extends Controller {
  static values = { cookie: String }

  // Back can show a copy of the page from before the bar was closed.
  connect() {
    if (document.cookie.split("; ").includes(`${this.cookieValue}=1`)) this.element.hidden = true
  }

  close() {
    const secure = location.protocol === "https:" ? "; secure" : ""
    document.cookie = `${this.cookieValue}=1; path=/; max-age=${THIRTY_DAYS}; samesite=lax${secure}`
    this.element.hidden = true
  }
}
