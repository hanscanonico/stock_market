import { Controller } from "@hotwired/stimulus"
import { fullDate } from "chart_calendar"
import { loadChartJs } from "chart_js_loader"

// Redrawing a century of daily closes keeps a phone busy for a third of a second.
const LONG_HISTORY = 5000
const REST_BETWEEN_REDRAWS = 60 * 1000

export default class extends Controller {
  static targets = ["canvas", "status", "livePoint", "reset"]
  static values = {
    data: Object,
    url: String,
    loadingMessage: String,
    errorMessage: String,
    type: String,
    options: Object
  }

  #overlays = new Map()
  #dataRequest = null
  #redrawnAt = -Infinity

  async connect() {
    this.#showStatus(this.loadingMessageValue)
    const request = this.#dataRequest = new AbortController()
    const [chartJsLoaded, data] = await Promise.all([loadChartJs(), this.#loadData(request.signal)])
    if (request.signal.aborted || !this.element.isConnected) return
    // Load Chart.js here so a failed fetch degrades to a warning instead of
    // throwing "window.Chart is not a constructor" on a blank canvas.
    if (!chartJsLoaded) {
      console.warn("stock-chart: Chart.js failed to load; price chart unavailable")
      this.#showError()
      return
    }
    if (!data) {
      console.warn("stock-chart: chart data failed to load")
      this.#showError()
      return
    }
    // Zoom is optional — its failure must not blank the chart.
    try {
      await this.loadZoomPlugin()
    } catch {
      console.warn("stock-chart: zoom plugin failed to load; pan/zoom disabled")
    }
    if (request.signal.aborted || !this.element.isConnected) return
    this.createChart(data)
    this.#endWithLivePoint()
    this.#drawOverlays()
    if (this.hasStatusTarget) this.statusTarget.hidden = true
    window.dispatchEvent(new CustomEvent("price-chart:ready"))
  }

  async #loadData(signal) {
    if (!this.urlValue) return this.dataValue
    try {
      const response = await fetch(this.urlValue, {
        headers: { Accept: "application/json" },
        signal
      })
      return response.ok ? await response.json() : null
    } catch {
      return null
    }
  }

  #showError() {
    this.#showStatus(this.errorMessageValue, { failed: true })
  }

  #showStatus(message, { failed = false } = {}) {
    this.element.classList.toggle("is-chartless", failed)
    if (!this.hasStatusTarget) return
    this.statusTarget.textContent = message
    this.statusTarget.classList.toggle("is-error", failed)
    this.statusTarget.hidden = false
  }

  async loadZoomPlugin() {
    // The zoom UMD self-registers against the global Chart on import.
    await import("chartjs-plugin-zoom")
  }

  createChart(data) {
    const options = this.optionsValue

    if (options.plugins?.zoom) {
      const { zoom, pan } = options.plugins.zoom
      zoom.onZoomComplete = pan.onPanComplete = () => this.#announceZoom()
    }

    if (this.hasLivePointTarget) {
      options.plugins.tooltip = { callbacks: { title: ([point]) => point && this.#dayName(point.label) } }
    }

    this.chart = new window.Chart(this.canvasTarget, { type: this.typeValue || "line", data, options })
  }

  #announceZoom() {
    const { min, max } = this.chart.scales.x
    if (this.hasResetTarget) this.resetTarget.hidden = !this.chart.isZoomedOrPanned()
    window.dispatchEvent(new CustomEvent("price-chart:zoom", { detail: { min, max } }))
  }

  livePointTargetConnected() {
    if (!this.chart || this.#resting) return
    const days = this.chart.data.labels.length
    if (!this.#endWithLivePoint()) return

    this.#redrawnAt = performance.now()
    this.chart.update()
    if (this.chart.data.labels.length > days) window.dispatchEvent(new CustomEvent("price-chart:ready"))
  }

  get #resting() {
    return this.chart.data.labels.length > LONG_HISTORY && performance.now() - this.#redrawnAt < REST_BETWEEN_REDRAWS
  }

  // The daily closes stop at the last session stored: the price of the moment comes after them.
  #endWithLivePoint() {
    if (!this.hasLivePointTarget) return false
    const { date, price } = this.livePointTarget.dataset
    const { labels, datasets } = this.chart.data
    const closes = datasets.find(dataset => !dataset.overlay)
    const drawn = labels.at(-1) === date
    if (!price || labels.at(-1) > date || (drawn && closes.data.at(-1) === price)) return false

    if (!drawn) labels.push(date)
    closes.data[labels.length - 1] = price
    const { rising, falling } = closes.trends
    Object.assign(closes, Number(price) < Number(closes.data[0]) ? falling : rising)
    return true
  }

  #dayName(day) {
    const { date, note } = this.livePointTarget.dataset
    return day === date && note ? `${fullDate(day)}, ${note}` : fullDate(day)
  }

  changeType(event) {
    const newType = event.currentTarget.dataset.chartType
    this.typeValue = newType

    this.element.querySelectorAll('[data-chart-type]').forEach(btn => {
      btn.classList.toggle('active', btn === event.currentTarget)
    })

    if (this.chart) {
      this.chart.config.type = newType
      this.chart.update()
    }
  }

  replaceIndicatorDatasets(kind, datasets) {
    this.#overlays.set(kind, datasets.map(dataset => ({ ...dataset, overlay: kind })))
    this.#drawOverlays()
  }

  removeIndicatorDatasets(kind) {
    this.#overlays.delete(kind)
    this.#drawOverlays()
  }

  #drawOverlays() {
    if (!this.chart) return
    const series = this.chart.data.datasets.filter(d => !d.overlay)
    this.chart.data.datasets = [...series, ...[...this.#overlays.values()].flat()]
    this.chart.update()
  }

  resetZoom() {
    if (!this.chart) return

    // The button is about to go, and the keyboard's place on the page would go with it.
    if (document.activeElement === this.resetTarget) this.element.querySelector("[data-chart-type].active").focus()
    this.chart.resetZoom()
    window.dispatchEvent(new CustomEvent("price-chart:zoom-reset"))
  }

  disconnect() {
    this.#dataRequest?.abort()
    this.chart?.destroy()
    this.chart = null
  }
}
