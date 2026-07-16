import { Controller } from "@hotwired/stimulus"

// Fires a PostHog event named by data-analytics-event-value when the wired
// action triggers. Silent no-op until the cookie-consent controller has
// loaded PostHog, so tracking stays consent-gated.
export default class extends Controller {
  static values = { event: String }

  async track() {
    if (!window.__posthogLoaded || !this.eventValue) return

    try {
      const posthog = (await import("posthog-js")).default
      posthog.capture(this.eventValue)
    } catch {
      // Analytics must never break the interaction it decorates.
    }
  }
}
