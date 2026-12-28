import { Controller } from "@hotwired/stimulus"

// PostHog asks its own server for the parts that not every site needs. Null: it goes on without that one (ADR 0018).
function fromOurAddress(script) {
  const part = script.src.match(/([\w-]+)\.js/)?.[1]
  try {
    script.src = import.meta.resolve(`posthog-js/${part}`)
    return script
  } catch {
    return null
  }
}

// Asked by each tracker before it sends: another tab may have refused since, or Back may have brought this page back.
function accepted() {
  return localStorage.getItem("cookie_consent") === "accepted"
}

export default class extends Controller {
  static targets = ["banner"]

  connect() {
    // Back can show a copy of the page from before the answer, with the banner in it.
    this.#hideBanner()

    const choice = localStorage.getItem("cookie_consent")
    if (choice === "accepted") {
      this.#shareChoiceWithServer(choice)
      this.loadAnalytics()
      this.loadPostHog()
    } else if (choice === "refused") {
      this.#shareChoiceWithServer(choice)
      this.#forgetTrackers()
    } else {
      this.#clearChoiceForServer()
      this.reopen()
    }
  }

  // Another tab has an answer, or Back shows this page as it was before one.
  catchUp({ key, persisted }) {
    if (key === "cookie_consent" || persisted) this.connect()
  }

  accept() {
    this.#choose("accepted")
    this.loadAnalytics()
    this.loadPostHog()
  }

  // Loaded trackers can't be unloaded. The other tabs, where nobody just clicked, keep theirs asleep until their next page.
  refuse() {
    this.#choose("refused")
    if (this.#analyticsRunning()) location.reload()
    else this.#forgetTrackers()
  }

  reopen() {
    this.bannerTarget.removeAttribute("hidden")
  }

  loadAnalytics() {
    if (document.querySelector('script[src*="googletagmanager"]')) return

    const measurementId = this.bannerTarget.dataset.measurementId
    if (!measurementId) return

    Object.defineProperty(window, `ga-disable-${measurementId}`, { get: () => !accepted() })

    const script = document.createElement("script")
    script.async = true
    script.src = `https://www.googletagmanager.com/gtag/js?id=${measurementId}`
    document.head.appendChild(script)

    window.dataLayer = window.dataLayer || []
    function gtag() { window.dataLayer.push(arguments) }
    gtag("js", new Date())
    gtag("config", measurementId)
  }

  #choose(choice) {
    localStorage.setItem("cookie_consent", choice)
    this.#hideBanner()
    this.#shareChoiceWithServer(choice)
    this.#countChoice(choice)
  }

  #hideBanner() {
    this.bannerTarget.setAttribute("hidden", "")
  }

  // Sent without cookies, so the tally cannot be tied to anyone; keepalive lets it outlive refuse()'s reload.
  #countChoice(choice) {
    fetch(this.bannerTarget.dataset.choicesUrl, {
      method: "POST",
      body: new URLSearchParams({ choice }),
      credentials: "omit",
      keepalive: true
    }).catch(() => {})
  }

  // localStorage never reaches the server. Keep in sync with AnalyticsConsent.
  #shareChoiceWithServer(choice) {
    const secure = location.protocol === "https:" ? "; secure" : ""
    document.cookie = `cookie_consent=${choice}; path=/; max-age=31536000; samesite=lax${secure}`
  }

  #clearChoiceForServer() {
    document.cookie = "cookie_consent=; path=/; max-age=0; samesite=lax"
  }

  #analyticsRunning() {
    return Boolean(window.__posthogLoaded || document.querySelector('script[src*="googletagmanager"]'))
  }

  // Google Analytics sets _ga* on the parent domain; PostHog keeps ph_* in a cookie and in both storages.
  async #forgetTrackers() {
    if (window.__posthogLoaded) this.#switchPosthog(await this.#loadPosthog(), { asleep: true })

    const tracker = /^(_ga|ph_)/
    const parentDomain = location.hostname.split(".").slice(-2).join(".")
    document.cookie.split("; ").map((pair) => pair.split("=")[0]).filter((name) => tracker.test(name)).forEach((name) => {
      document.cookie = `${name}=; path=/; max-age=0`
      document.cookie = `${name}=; path=/; max-age=0; domain=.${parentDomain}`
    })
    for (const storage of [localStorage, sessionStorage]) {
      Object.keys(storage).filter((key) => tracker.test(key)).forEach((key) => storage.removeItem(key))
    }
  }

  // Dynamic, so that a blocked file can't stop this controller from registering: the banner works without PostHog.
  async #loadPosthog() {
    try {
      return (await import("posthog-js")).default
    } catch {
      console.warn("cookie-consent: posthog failed to load; analytics disabled")
      return null
    }
  }

  #switchPosthog(posthog, { asleep }) {
    posthog.set_config({ disable_persistence: asleep, disable_session_recording: asleep })
  }

  async loadPostHog() {
    // Signing in is a Turbo visit, not a page load, so a loaded PostHog still has to learn who this is.
    if (window.__posthogLoaded) {
      const posthog = await this.#loadPosthog()
      if (posthog.config.disable_persistence) this.#startAnew(posthog)
      return this.#identify(posthog)
    }

    const key = document.querySelector('meta[name="posthog-key"]')?.content
    const host = document.querySelector('meta[name="posthog-host"]')?.content
    if (!key) return

    const posthog = await this.#loadPosthog()
    // A Turbo visit during the import reconnects this controller, so a second call gets here too.
    if (!posthog || window.__posthogLoaded || !accepted()) return

    posthog.init(key, {
      api_host: host,
      person_profiles: "identified_only",
      prepare_external_dependency_script: fromOurAddress,
      before_send: (event) => (accepted() ? event : null),
      session_recording: {
        maskAllInputs: true,
        maskTextSelector: "*"
      }
    })

    this.#identify(posthog)

    this.#captureTurboVisits(posthog)

    window.__posthogLoaded = true
  }

  // The visitor who refused was forgotten: accepting later makes them somebody else.
  #startAnew(posthog) {
    posthog.reset()
    this.#switchPosthog(posthog, { asleep: false })
  }

  #identify(posthog) {
    const userId = document.querySelector('meta[name="posthog-user-id"]')?.content
    if (!userId) return

    const person = document.querySelector('meta[name="posthog-person"]').content
    posthog?.identify(userId, JSON.parse(person))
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
