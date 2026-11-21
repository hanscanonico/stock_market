import { Controller } from "@hotwired/stimulus"
import { loadChartJs } from "chart_js_loader"

export default class extends Controller {
  static targets = ["canvas", "status"]
  static values = {
    data: Object,
    url: String,
    errorMessage: String,
    type: String,
    options: Object
  }

  pendingDatasets = []
  #pendingIndicatorDatasets = new Map()
  #dataRequest = null

  async connect() {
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
    if (!this.element.isConnected) return
    this.createChart(data)
    this.#flushPendingDatasets()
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
    if (!this.hasStatusTarget) return
    this.statusTarget.textContent = this.errorMessageValue
    this.statusTarget.classList.add("is-error")
  }

  async loadZoomPlugin() {
    // hammerjs must load first — chartjs-plugin-zoom needs window.Hammer for pan.
    await import("hammerjs")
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

    this.element.querySelectorAll('.chart-btn').forEach(btn => {
      btn.classList.remove('active')
    })
    event.currentTarget.classList.add('active')
    
    if (this.chart) {
      this.chart.config.type = newType
      this.chart.update()
    }
  }

  addDatasets(datasets) {
    if (!this.chart) {
      this.pendingDatasets.push(...datasets)
      return
    }
    datasets.forEach(dataset => {
      const i = this.chart.data.datasets.findIndex(d => d.label === dataset.label)
      if (i !== -1) {
        this.chart.data.datasets[i] = dataset
      } else {
        this.chart.data.datasets.push(dataset)
      }
    })
    this.chart.update()
  }

  #flushPendingDatasets() {
    this.#pendingIndicatorDatasets.forEach((datasets, prefix) => this.replaceIndicatorDatasets(prefix, datasets))
    this.#pendingIndicatorDatasets.clear()
    if (this.pendingDatasets.length === 0) return
    this.addDatasets(this.pendingDatasets)
    this.pendingDatasets = []
  }

  replaceIndicatorDatasets(prefix, datasets) {
    if (!this.chart) {
      this.#pendingIndicatorDatasets.set(prefix, datasets)
      return
    }
    this.chart.data.datasets = this.chart.data.datasets.filter(d => !d.label?.startsWith(prefix))
    datasets.forEach(d => this.chart.data.datasets.push(d))
    this.chart.update()
  }

  replaceSmaDatasets(datasets) {
    this.replaceIndicatorDatasets('SMA', datasets)
  }

  resetZoom() {
    if (this.chart) {
      this.chart.resetZoom()
      window.dispatchEvent(new CustomEvent("price-chart:zoom-reset"))
    }
  }

  disconnect() {
    this.#dataRequest?.abort()
    if (this.chart) {
      this.chart.destroy()
    }
  }
}
