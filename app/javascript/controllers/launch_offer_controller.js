import { Controller } from "@hotwired/stimulus"

// Keep in sync with LaunchOfferHelper, which leaves the bar out while this cookie lasts.
const CLOSED = "launch_offer_closed=1"
const THIRTY_DAYS = 30 * 24 * 60 * 60

export default class extends Controller {
  // Back can show a copy of the page from before the bar was closed.
  connect() {
    if (document.cookie.split("; ").includes(CLOSED)) this.element.hidden = true
  }

  close() {
    const secure = location.protocol === "https:" ? "; secure" : ""
    document.cookie = `${CLOSED}; path=/; max-age=${THIRTY_DAYS}; samesite=lax${secure}`
    this.element.hidden = true
  }
}
