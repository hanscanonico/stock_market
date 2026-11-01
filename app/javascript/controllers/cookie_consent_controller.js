import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["banner", "overlay"]

  connect() {
    if (this.hasConsent() === "accepted") {
      this.loadAnalytics()
      this.loadPostHog()
    } else {
      this.bannerTarget.removeAttribute("hidden")
      this.overlayTarget.removeAttribute("hidden")
    }
  }

  accept() {
    localStorage.setItem("cookie_consent", "accepted")
    this.bannerTarget.setAttribute("hidden", "")
    this.overlayTarget.setAttribute("hidden", "")
    this.loadAnalytics()
    this.loadPostHog()
  }


  hasConsent() {
    return localStorage.getItem("cookie_consent")
  }

  loadAnalytics() {
    if (document.querySelector('script[src*="googletagmanager"]')) return

    const measurementId = this.element.dataset.measurementId
    if (!measurementId) return

    const script = document.createElement("script")
    script.async = true
    script.src = `https://www.googletagmanager.com/gtag/js?id=${measurementId}`
    document.head.appendChild(script)

    window.dataLayer = window.dataLayer || []
    function gtag() { window.dataLayer.push(arguments) }
    gtag("js", new Date())
    gtag("config", measurementId)
  }

  // Dynamic import so a blocked CDN fetch can't stop this controller from
  // registering — the consent banner must still work without posthog.
  async #loadPosthog() {
    try {
      return (await import("posthog-js")).default
    } catch {
      console.warn("cookie-consent: posthog failed to load; analytics disabled")
      return null
    }
  }

  async loadPostHog() {
    if (window.__posthogLoaded) return

    const key = document.querySelector('meta[name="posthog-key"]')?.content
    const host = document.querySelector('meta[name="posthog-host"]')?.content
    if (!key) return

    const posthog = await this.#loadPosthog()
    // A Turbo visit during the import reconnects this controller, so a second call gets here too.
    if (!posthog || window.__posthogLoaded) return

    posthog.init(key, {
      api_host: host,
      person_profiles: "identified_only",
      session_recording: {
        maskAllInputs: true,
        maskTextSelector: "*"
      }
    })

    const userId = document.querySelector('meta[name="posthog-user-id"]')?.content
    if (userId) posthog.identify(userId)

    this.#captureTurboVisits(posthog)

    window.__posthogLoaded = true
  }

  #captureTurboVisits(posthog) {
    // A stale-asset reload still fires turbo:load, on the old URL; init records the reloaded page.
    let reloading = false
    document.addEventListener("turbo:reload", () => { reloading = true })

    // init records the landing page, whose own turbo:load can fire later, with empty timing.
    document.addEventListener("turbo:load", (event) => {
      if (event.detail.timing.visitStart && !reloading) posthog.capture("$pageview")
    })
  }
}
