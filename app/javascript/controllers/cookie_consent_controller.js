import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["banner", "overlay"]

  connect() {
    if (this.hasConsent() === "accepted") {
      this.#shareConsentWithServer()
      this.loadAnalytics()
      this.loadPostHog()
    } else {
      this.#clearConsentForServer()
      this.bannerTarget.removeAttribute("hidden")
      this.overlayTarget.removeAttribute("hidden")
    }
  }

  accept() {
    localStorage.setItem("cookie_consent", "accepted")
    this.bannerTarget.setAttribute("hidden", "")
    this.overlayTarget.setAttribute("hidden", "")
    this.#shareConsentWithServer()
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

  // localStorage never reaches the server. Keep in sync with AnalyticsConsent.
  #shareConsentWithServer() {
    const secure = location.protocol === "https:" ? "; secure" : ""
    document.cookie = `cookie_consent=accepted; path=/; max-age=31536000; samesite=lax${secure}`
  }

  #clearConsentForServer() {
    document.cookie = "cookie_consent=; path=/; max-age=0; samesite=lax"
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
    // Signing in is a Turbo visit, not a page load, so a loaded PostHog still has to learn who this is.
    if (window.__posthogLoaded) return this.#identify(await this.#loadPosthog())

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

    this.#identify(posthog)

    this.#captureTurboVisits(posthog)

    window.__posthogLoaded = true
  }

  // Keep the property in sync with PosthogSettings::INTERNAL_USER_PROPERTY.
  #identify(posthog) {
    const userId = document.querySelector('meta[name="posthog-user-id"]')?.content
    if (!userId) return

    const internal = document.querySelector('meta[name="posthog-internal-user"]')?.content === "true"
    posthog?.identify(userId, internal ? { $internal_or_test_user: true } : undefined)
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
