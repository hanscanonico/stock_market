import { Controller } from "@hotwired/stimulus"

// Base class for paned indicator charts rendered below the main stock chart
// (shared/_indicator_pane.html.erb). Each indicator subclasses this under the
// "<kind dasherized>-chart" identifier and customizes via `static chartConfig`:
//
//   type        — Chart.js chart type, "line" (default) or "bar"
//   yMin / yMax — fixed y-axis bounds (omit to autoscale)
//   yTickValues — only these y-axis values get tick labels; omit to autoscale
//                 ticks (capped at 4 unless zeroLine is set)
//   band        — { upper, lower } dashed reference lines (red upper, green
//                 lower) with matching grid-line highlights
//   zeroLine    — dashed gray reference line at 0 with grid-line highlight
//
// The pane listens for "indicator:<kind>-datasets-changed" dispatched by
// indicator_controller.js and follows the price chart's zoom events.
export default class extends Controller {
  static targets = ["canvas"]
  static chartConfig = {}

  #chart = null
  #chartJsLoad = null
  #latestRequest = 0
  #zoomHandler = null
  #resetHandler = null
  #datasetsHandler = null

  connect() {
    this.#zoomHandler = this.#handlePriceChartZoom.bind(this)
    this.#resetHandler = this.#handlePriceChartZoomReset.bind(this)
    this.#datasetsHandler = this.#handleDatasetsChanged.bind(this)
    window.addEventListener("price-chart:zoom", this.#zoomHandler)
    window.addEventListener("price-chart:zoom-reset", this.#resetHandler)
    document.body.addEventListener(this.#datasetsEventName, this.#datasetsHandler)
    // Listeners must be attached before awaiting Chart.js: indicator_controller
    // dispatches on its own connect, and those events would otherwise be missed.
    this.#chartJsLoad = this.#loadChartJs()
  }

  disconnect() {
    window.removeEventListener("price-chart:zoom", this.#zoomHandler)
    window.removeEventListener("price-chart:zoom-reset", this.#resetHandler)
    document.body.removeEventListener(this.#datasetsEventName, this.#datasetsHandler)
    if (this.#chart) {
      this.#chart.destroy()
      this.#chart = null
    }
  }

  get #config() {
    return this.constructor.chartConfig
  }

  // "stochastic-rsi-chart" → "indicator:stochastic_rsi-datasets-changed":
  // event kinds use underscores (see indicator_controller.js / config.kind)
  // while identifiers are dasherized
  get #datasetsEventName() {
    const kind = this.identifier.replace(/-chart$/, "").replace(/-/g, "_")
    return `indicator:${kind}-datasets-changed`
  }

  // Resolves once Chart.js is usable, or false when it never loaded. Awaited by
  // the datasets handler rather than probed, so an event arriving mid-fetch is
  // served instead of dropped.
  async #loadChartJs() {
    try {
      await import("chart.js")
    } catch {
      console.warn("paned-indicator-chart: Chart.js failed to load; indicator pane unavailable")
      return false
    }
    if (typeof window.Chart === "undefined") {
      console.warn("paned-indicator-chart: Chart.js failed to load; indicator pane unavailable")
      return false
    }
    return true
  }

  // The empty branch hides synchronously while the rest awaits Chart.js, so a
  // later event can otherwise be overtaken by an earlier one still mid-fetch.
  // Every invocation claims a sequence number and bails once superseded, leaving
  // the pane reflecting the most recent event.
  async #handleDatasetsChanged({ detail: { datasets } }) {
    const request = ++this.#latestRequest

    if (datasets.length === 0) {
      this.element.hidden = true
      return
    }
    if (!(await this.#chartJsLoad)) return
    if (!this.element.isConnected) return
    if (request !== this.#latestRequest) return

    this.#replaceDatasets(datasets)
  }

  // Synchronous from here down: indicator_controller dispatches twice on load
  // (datasetsValueChanged, then stockChartOutletConnected), and an await between
  // the `!this.#chart` check and construction would let both build on one canvas.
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
    const { type = "line", yMin, yMax } = this.#config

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
    const { yTickValues, zeroLine } = this.#config
    if (yTickValues) {
      return { ...base, callback: (val) => yTickValues.includes(val) ? val : null }
    }
    if (zeroLine) return base
    return { ...base, maxTicksLimit: 4 }
  }

  #gridColor() {
    const { band, zeroLine } = this.#config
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
    const { band, zeroLine } = this.#config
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
