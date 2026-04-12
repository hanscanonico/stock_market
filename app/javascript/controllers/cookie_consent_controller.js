import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["banner", "overlay"]

  connect() {
    if (this.hasConsent() === "accepted") {
      this.loadAnalytics()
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
}
