import { Controller } from "@hotwired/stimulus"
import { loadChartJs } from "chart_js_loader"

export default class extends Controller {
  static targets = ["canvas", "status"]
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
    const ctx = this.canvasTarget.getContext('2d')
    const options = this.optionsValue || {}

    if (options.plugins?.zoom) {
      const dispatch = (chart) => {
        const { min, max } = chart.scales.x
        window.dispatchEvent(new CustomEvent("price-chart:zoom", { detail: { min, max } }))
      }
      options.plugins.zoom.zoom = { ...options.plugins.zoom.zoom, onZoomComplete: ({ chart }) => dispatch(chart) }
      options.plugins.zoom.pan = { ...options.plugins.zoom.pan, onPanComplete: ({ chart }) => dispatch(chart) }
    }

    this.chart = new window.Chart(ctx, {
      type: this.typeValue || 'line',
      data,
      options: options
    })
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
    if (this.chart) {
      this.chart.resetZoom()
      window.dispatchEvent(new CustomEvent("price-chart:zoom-reset"))
    }
  }

  disconnect() {
    this.#dataRequest?.abort()
    this.chart?.destroy()
    this.chart = null
  }
}
