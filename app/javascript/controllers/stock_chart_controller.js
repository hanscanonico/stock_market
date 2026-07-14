import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["canvas"]
  static values = {
    data: Object,
    type: String,
    options: Object
  }

  pendingDatasets = []

  async connect() {
    // Await Chart.js explicitly rather than assuming application.js has finished
    // loading it: a slow/failed fetch would otherwise reach createChart() and throw
    // "window.Chart is not a constructor", leaving a blank chart area.
    try {
      await import("chart.js")
    } catch {
      console.warn("stock-chart: Chart.js failed to load; price chart unavailable")
      return
    }
    if (!this.element.isConnected) return
    if (typeof window.Chart === "undefined") {
      console.warn("stock-chart: Chart.js failed to load; price chart unavailable")
      return
    }
    // Zoom/pan is optional chrome — a failure here must not blank the price chart.
    try {
      await this.loadZoomPlugin()
    } catch {
      console.warn("stock-chart: zoom plugin failed to load; pan/zoom disabled")
    }
    if (!this.element.isConnected) return
    this.createChart()
    this.#flushPendingDatasets()
  }

  async loadZoomPlugin() {
    // Hammer.js must be loaded first — chartjs-plugin-zoom uses window.Hammer for pan support.
    await import("hammerjs")
    // The UMD bundle self-registers against the global Chart on import; no explicit register needed.
    await import("chartjs-plugin-zoom")
  }

  createChart() {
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
      data: this.dataValue,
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
    if (this.pendingDatasets.length === 0) return
    this.addDatasets(this.pendingDatasets)
    this.pendingDatasets = []
  }

  replaceIndicatorDatasets(prefix, datasets) {
    if (!this.chart) return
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
    if (this.chart) {
      this.chart.destroy()
    }
  }
}
