import { Controller } from "@hotwired/stimulus"
import { pricesPaused } from "controllers/live_pause_controller"

// Seconds. The slowest pages ask once a minute.
const SEEN_MOVING_WITHIN = 120
const FADE = 1200

// Colours a price that a refresh has just changed, green for a rise and red for a fall, and lets it fade. One that
// replaces an old price is left alone: a last close, or that of a tab long out of sight.
export default class extends Controller {
  tint({ detail: { currentElement: shown, newElement: next } }) {
    if (!shown.dataset.priceOf || shown.dataset.priceOf !== next?.dataset.priceOf) return
    if (shown.textContent === next.textContent || pricesPaused()) return

    const change = next.dataset.price - shown.dataset.price
    const seconds = next.dataset.priceAt - shown.dataset.priceAt
    if (!change || !(seconds <= SEEN_MOVING_WITHIN)) return
    // The exchange rate can turn a small move round. NaN for a price that isn't converted.
    if (change * (next.dataset.priceConverted - shown.dataset.priceConverted) < 0) return
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    const color = `var(--${change > 0 ? "positive" : "negative"})`
    shown.animate([{ color }, { color, offset: 0.25 }], { duration: FADE, easing: "ease-out" })
  }
}
