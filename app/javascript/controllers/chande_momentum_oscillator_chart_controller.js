import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["canvas"]

  #zoomHandler = null
  #resetHandler = null
  #datasetsHandler = null
  #chart = null

  connect() {
    this.#zoomHandler = this.#handlePriceChartZoom.bind(this)
    this.#resetHandler = this.#handlePriceChartZoomReset.bind(this)
    this.#datasetsHandler = this.#handleDatasetsChanged.bind(this)
    window.addEventListener("price-chart:zoom", this.#zoomHandler)
    window.addEventListener("price-chart:zoom-reset", this.#resetHandler)
    document.body.addEventListener("indicator:chande_momentum_oscillator-datasets-changed", this.#datasetsHandler)
  }

  disconnect() {
    window.removeEventListener("price-chart:zoom", this.#zoomHandler)
    window.removeEventListener("price-chart:zoom-reset", this.#resetHandler)
    document.body.removeEventListener("indicator:chande_momentum_oscillator-datasets-changed", this.#datasetsHandler)
    if (this.#chart) {
      this.#chart.destroy()
      this.#chart = null
    }
  }

  #handleDatasetsChanged({ detail: { datasets } }) {
    this.#replaceDatasets(datasets)
  }

  #replaceDatasets(datasets) {
    if (datasets.length === 0) {
      this.element.hidden = true
      return
    }

    const labels = this.#getLabels()

    if (!this.#chart) {
      this.#createChart(labels, datasets)
    } else {
      this.#chart.data.labels = labels
      this.#chart.data.datasets = datasets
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

    const ctx = this.canvasTarget.getContext("2d")
    this.#chart = new window.Chart(ctx, {
      type: "line",
      data: { labels, datasets },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: false,
        interaction: { mode: "index", intersect: false },
        layout: { padding: { right: rightPad } },
        plugins: {
          legend: { display: false },
          tooltip: {},
          zoom: {
            pan: { enabled: false },
            zoom: { wheel: { enabled: false }, pinch: { enabled: false } }
          }
        },
        scales: {
          x: { display: false },
          y: {
            afterFit: (scale) => {
              const stockChart = this.#stockChart()
              if (stockChart?.chartArea?.left) scale.width = stockChart.chartArea.left
            },
            ticks: {
              // Chart.js requires literal color values; CSS custom properties are not supported here
              color: "rgba(0,0,0,0.5)",
              font: { size: 10 },
              maxTicksLimit: 4
            },
            grid: { color: "rgba(0,0,0,0.05)" }
          }
        }
      }
    })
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
