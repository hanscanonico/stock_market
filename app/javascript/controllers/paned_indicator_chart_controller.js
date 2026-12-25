import { Controller } from "@hotwired/stimulus"
import { indicatorLabel, paneAxisLabel } from "chart_figures"

// Settings come from the indicator's `pane` entry in config/indicators.yml, and its series from indicator_controller.js.
export default class extends Controller {
  static targets = ["canvas", "plot"]
  static values = { settings: Object }

  #chart = null
  #zoomHandler = null
  #resetHandler = null
  #readyHandler = null
  #datasets = []

  connect() {
    this.#zoomHandler = this.#handlePriceChartZoom.bind(this)
    this.#resetHandler = this.#handlePriceChartZoomReset.bind(this)
    this.#readyHandler = this.#draw.bind(this)
    window.addEventListener("price-chart:zoom", this.#zoomHandler)
    window.addEventListener("price-chart:zoom-reset", this.#resetHandler)
    window.addEventListener("price-chart:ready", this.#readyHandler)
  }

  disconnect() {
    window.removeEventListener("price-chart:zoom", this.#zoomHandler)
    window.removeEventListener("price-chart:zoom-reset", this.#resetHandler)
    window.removeEventListener("price-chart:ready", this.#readyHandler)
    // Still connected means a drag moved the pane, or the block around it: keep its chart.
    if (this.#chart && !this.element.isConnected) {
      this.#chart.destroy()
      this.#chart = null
    }
  }

  // An indicator can call this before connect().
  replaceIndicatorDatasets(_kind, datasets) {
    this.#datasets = datasets
    this.plotTarget.hidden = datasets.length === 0
    this.#draw()
  }

  // Borrows the labels and x range of the price chart, so each new price chart draws the pane again.
  #draw() {
    const stock = this.#stockChart()
    if (!stock || this.#datasets.length === 0) return

    const labels = stock.data.labels
    const allDatasets = [...this.#referenceDatasets(labels.length), ...this.#datasets]

    if (!this.#chart) {
      this.#createChart(labels, allDatasets)
    } else {
      this.#chart.data.labels = labels
      this.#chart.data.datasets = allDatasets
      this.#chart.update()
    }
    this.#zoomTo(stock.scales.x)
  }

  #stockChart() {
    const element = this.element.closest("[data-controller~='stock-chart']")
    return element && this.application.getControllerForElementAndIdentifier(element, "stock-chart")?.chart
  }

  #rightOfStockChart() {
    const { chartArea, width } = this.#stockChart() ?? {}
    return chartArea ? Math.max(0, width - chartArea.right) : 4
  }

  #createChart(labels, datasets) {
    const { type = "line", yMin, yMax, yTickValues } = this.settingsValue
    const placesMarks = yTickValues && [yMin, yMax].every(Number.isFinite)

    const ctx = this.canvasTarget.getContext("2d")
    this.#chart = new window.Chart(ctx, {
      type,
      data: { labels, datasets },
      options: {
        layout: { padding: () => ({ right: this.#rightOfStockChart() }) },
        plugins: {
          legend: { display: false },
          tooltip: {
            // A bar is hovered even where it has no value, as in the warmup, and Chart.js would write 0.
            filter: (item) => !item.dataset.label?.startsWith("_ref") && item.parsed.y !== null,
            callbacks: { label: indicatorLabel }
          }
        },
        scales: {
          x: { display: false, offset: false },
          y: {
            afterFit: (scale) => {
              const stockChart = this.#stockChart()
              if (stockChart?.chartArea?.left) scale.width = stockChart.chartArea.left
            },
            ...(yMin !== undefined && { min: yMin }),
            ...(yMax !== undefined && { max: yMax }),
            // Chart.js would offer round steps, such as 0, 20, 40, and the callback can only take marks away.
            ...(placesMarks && {
              afterBuildTicks: (scale) => { scale.ticks = yTickValues.map((value) => ({ value })) }
            }),
            ticks: this.#tickOptions()
          }
        }
      }
    })
  }

  #tickOptions() {
    const { yTickValues } = this.settingsValue
    const font = { size: 10 }
    if (yTickValues) return { font, callback: (val) => yTickValues.includes(val) ? val : null }

    // With 6 at most, some ranges would get a single mark.
    return { font, callback: paneAxisLabel, maxTicksLimit: 7 }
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
      borderDash: [4, 4]
    }))
  }

  #handlePriceChartZoom({ detail }) {
    this.#zoomTo(detail)
  }

  #zoomTo({ min, max }) {
    this.#chart?.zoomScale?.("x", { min, max }, "none")
  }

  #handlePriceChartZoomReset() {
    if (this.#chart?.resetZoom) {
      this.#chart.resetZoom()
    }
  }
}
