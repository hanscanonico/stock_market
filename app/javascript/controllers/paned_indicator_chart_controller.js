import { Controller } from "@hotwired/stimulus"
import { loadChartJs } from "chart_js_loader"

// Settings come from the indicator's `pane` entry in config/indicators.yml; fed by indicator_controller.js events.
export default class extends Controller {
  static targets = ["canvas"]
  static values = { kind: String, settings: Object }

  #chart = null
  #chartJsLoad = null
  #latestRequest = 0
  #zoomHandler = null
  #resetHandler = null
  #datasetsHandler = null
  #readyHandler = null
  #awaitingPriceChart = null

  connect() {
    this.#zoomHandler = this.#handlePriceChartZoom.bind(this)
    this.#resetHandler = this.#handlePriceChartZoomReset.bind(this)
    this.#datasetsHandler = this.#handleDatasetsChanged.bind(this)
    this.#readyHandler = this.#handlePriceChartReady.bind(this)
    window.addEventListener("price-chart:zoom", this.#zoomHandler)
    window.addEventListener("price-chart:zoom-reset", this.#resetHandler)
    window.addEventListener("price-chart:ready", this.#readyHandler)
    document.body.addEventListener(this.#datasetsEventName, this.#datasetsHandler)
    // Attach listeners before awaiting Chart.js — indicator_controller dispatches on its own connect.
    this.#chartJsLoad = this.#loadChartJs()
  }

  disconnect() {
    window.removeEventListener("price-chart:zoom", this.#zoomHandler)
    window.removeEventListener("price-chart:zoom-reset", this.#resetHandler)
    window.removeEventListener("price-chart:ready", this.#readyHandler)
    document.body.removeEventListener(this.#datasetsEventName, this.#datasetsHandler)
    if (this.#chart) {
      this.#chart.destroy()
      this.#chart = null
    }
  }

  get #datasetsEventName() {
    return `indicator:${this.kindValue}-datasets-changed`
  }

  // Awaited (not probed) by the datasets handler so an event arriving mid-fetch isn't dropped.
  async #loadChartJs() {
    const loaded = await loadChartJs()
    if (!loaded) {
      console.warn("paned-indicator-chart: Chart.js failed to load; indicator pane unavailable")
    }
    return loaded
  }

  // Each invocation claims a sequence number and bails once superseded, so an event
  // still awaiting Chart.js can't overtake a later one and leave the pane stale.
  async #handleDatasetsChanged({ detail: { datasets } }) {
    const request = ++this.#latestRequest

    if (datasets.length === 0) {
      this.#awaitingPriceChart = null
      this.element.hidden = true
      return
    }
    if (!(await this.#chartJsLoad)) return
    if (!this.element.isConnected) return
    if (request !== this.#latestRequest) return
    if (!this.#stockChart()) {
      this.#awaitingPriceChart = datasets
      return
    }

    this.#awaitingPriceChart = null
    this.#replaceDatasets(datasets)
  }

  // The pane borrows the price chart's labels, so it waits for that chart's data to arrive.
  #handlePriceChartReady() {
    if (!this.#awaitingPriceChart || !this.#stockChart()) return
    const datasets = this.#awaitingPriceChart
    this.#awaitingPriceChart = null
    this.#replaceDatasets(datasets)
  }

  // Synchronous from here: indicator_controller dispatches twice on load, and an
  // await before the `!this.#chart` check would let both build on one canvas.
  #replaceDatasets(datasets) {
    const labels = this.#getLabels()
    const allDatasets = [...this.#referenceDatasets(labels.length), ...datasets]

    if (!this.#chart) {
      this.#createChart(labels, allDatasets)
    } else {
      this.#chart.data.labels = labels
      this.#chart.data.datasets = allDatasets
      this.#chart.update()
    }

    this.element.hidden = false
  }

  #stockChart() {
    const el = document.querySelector("[data-controller~='stock-chart']")
    if (!el) return null
    return this.application.getControllerForElementAndIdentifier(el, "stock-chart")?.chart || null
  }

  #getLabels() {
    return this.#stockChart()?.data?.labels || []
  }

  #createChart(labels, datasets) {
    const stock = this.#stockChart()
    const rightPad = stock?.chartArea ? Math.max(0, stock.width - stock.chartArea.right) : 4
    const { type = "line", yMin, yMax } = this.settingsValue

    const ctx = this.canvasTarget.getContext("2d")
    this.#chart = new window.Chart(ctx, {
      type,
      data: { labels, datasets },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: false,
        interaction: { mode: "index", intersect: false },
        layout: { padding: { right: rightPad } },
        plugins: {
          legend: { display: false },
          tooltip: {
            filter: (item) => !item.dataset.label?.startsWith("_ref")
          },
          zoom: {
            pan: { enabled: false },
            zoom: { wheel: { enabled: false }, pinch: { enabled: false } }
          }
        },
        scales: {
          x: type === "bar" ? { display: false, offset: false } : { display: false },
          y: {
            afterFit: (scale) => {
              const stockChart = this.#stockChart()
              if (stockChart?.chartArea?.left) scale.width = stockChart.chartArea.left
            },
            ...(yMin !== undefined && { min: yMin }),
            ...(yMax !== undefined && { max: yMax }),
            ticks: this.#tickOptions(),
            grid: { color: this.#gridColor() }
          }
        }
      }
    })
  }

  // Chart.js requires literal color values; CSS custom properties are not supported here
  #tickOptions() {
    const base = { color: "rgba(0,0,0,0.5)", font: { size: 10 } }
    const { yTickValues, zeroLine } = this.settingsValue
    if (yTickValues) {
      return { ...base, callback: (val) => yTickValues.includes(val) ? val : null }
    }
    if (zeroLine) return base
    return { ...base, maxTicksLimit: 4 }
  }

  #gridColor() {
    const { band, zeroLine } = this.settingsValue
    if (band) {
      return (context) => {
        const val = context.tick?.value
        if (val === band.upper || val === band.lower) return "rgba(150,150,150,0.4)"
        return "rgba(0,0,0,0.05)"
      }
    }
    if (zeroLine) {
      return (context) => context.tick?.value === 0 ? "rgba(100,100,100,0.4)" : "rgba(0,0,0,0.05)"
    }
    return "rgba(0,0,0,0.05)"
  }

  #referenceDatasets(length) {
    const { band, zeroLine } = this.settingsValue
    const lines = []
    if (band) {
      lines.push(
        { value: band.upper, color: "rgba(239,68,68,0.4)" },
        { value: band.lower, color: "rgba(16,185,129,0.4)" }
      )
    }
    if (zeroLine) lines.push({ value: 0, color: "rgba(100,100,100,0.4)" })

    return lines.map(({ value, color }) => ({
      label: `_ref${value}`,
      type: "line",
      data: Array(length).fill(value),
      borderColor: color,
      borderWidth: 1,
      borderDash: [4, 4],
      pointRadius: 0,
      tension: 0,
      fill: false
    }))
  }

  #handlePriceChartZoom({ detail: { min, max } }) {
    if (this.#chart?.zoomScale) {
      this.#chart.zoomScale("x", { min, max }, "none")
    }
  }

  #handlePriceChartZoomReset() {
    if (this.#chart?.resetZoom) {
      this.#chart.resetZoom()
    }
  }
}
