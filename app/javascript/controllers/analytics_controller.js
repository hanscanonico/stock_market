import { Controller } from "@hotwired/stimulus"

// No-op until cookie_consent_controller has loaded PostHog, so tracking stays consent-gated.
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
