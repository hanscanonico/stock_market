import { Controller } from "@hotwired/stimulus"
import { fullDates } from "chart_calendar"
import { candles, showCandles } from "chart_candles"
import { loadChartJs } from "chart_js_loader"
import { dotOutages } from "chart_outage"

// Redrawing a century of daily closes keeps a phone busy for a third of a second.
const LONG_HISTORY = 5000
const REST_BETWEEN_REDRAWS = 60 * 1000
const KEY = "chart_type"

function keptType() {
  try {
    return localStorage.getItem(KEY)
  } catch {
    return null
  }
}

function keepType(type) {
  try {
    localStorage.setItem(KEY, type)
  } catch {
    // The choice then lasts as long as the page.
  }
}

const hasCandles = ({ datasets }) => Boolean(datasets.find(({ overlay }) => !overlay).candles)
const known = (price) => price === undefined ? null : Number(price)

export default class extends Controller {
  static targets = [
    "canvas", "status", "livePoint", "type", "candleStatus", "candleNote", "candleSpan",
    "zoom", "howToZoom", "zoomedIn", "daysInView"
  ]
  static values = {
    data: Object,
    url: String,
    candlesUrl: String,
    candleWords: Object,
    loadingMessage: String,
    errorMessage: String,
    options: Object
  }

  #overlays = new Map()
  #shownLines = new Map()
  #dataRequest = null
  #redrawnAt = -Infinity
  #asCandles = false
  #candlesOnTheWay = null

  async connect() {
    this.#choose(this.candlesUrlValue && keptType())
    this.#say(null)
    this.#noteSpan(null)
    this.#sayZoom()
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
    this.#showLines()
    this.#drawOverlays()
    this.#sayZoom()
    if (this.hasStatusTarget) this.statusTarget.hidden = true
    window.dispatchEvent(new CustomEvent("price-chart:ready"))
    // Candles chosen before the chart was there.
    if (this.#asCandles && !hasCandles(data)) this.#showType()
  }

  async #loadData(signal) {
    const withCandles = this.#asCandles && await this.#fetchCandles(signal)
    return withCandles || (this.urlValue ? this.#fetch(this.urlValue, signal) : this.dataValue)
  }

  // Without them, the line stays.
  async #fetchCandles(signal) {
    const data = await this.#fetch(this.candlesUrlValue, signal)
    if (signal.aborted) return
    this.#say(null)
    if (data && hasCandles(data)) return data
    if (!this.#asCandles) return

    this.#choose("line")
    this.#say("failed")
  }

  async #fetch(url, signal) {
    try {
      const response = await fetch(url, { headers: { Accept: "application/json" }, signal })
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
    const options = { plugins: {}, ...this.optionsValue }

    if (options.plugins.zoom) {
      const { zoom, pan } = options.plugins.zoom
      zoom.onZoomComplete = pan.onPanComplete = () => this.#announceZoom()
    }

    if (this.candlesUrlValue) this.#drawType(options, data)
    dotOutages(data)
    this.chart = new window.Chart(this.canvasTarget, { type: "line", data, options, plugins: [candles, this.#note] })
  }

  #announceZoom() {
    const { min, max } = this.chart.scales.x
    this.#sayZoom()
    window.dispatchEvent(new CustomEvent("price-chart:zoom", { detail: { min, max } }))
  }

  // A chart can't zoom without its plugin, nor over a single day.
  #sayZoom() {
    if (!this.hasZoomTarget) return

    const zoomed = this.chart?.isZoomedOrPanned?.()
    this.howToZoomTarget.hidden = zoomed !== false || this.chart.data.labels.length < 2
    this.zoomedInTarget.hidden = !zoomed
    if (!zoomed) return

    const { data: { labels }, scales: { x } } = this.chart
    this.daysInViewTarget.textContent = fullDates(labels[x.min], labels[x.max])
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
    const { date, price, low, high, note, amounts } = this.livePointTarget.dataset
    if (amounts) return this.#endLinesOn(date, JSON.parse(amounts))

    const { labels } = this.chart.data
    const closes = this.#closes
    const drawn = labels.at(-1) === date
    this.chart.data.unfinished = note && { day: date, note }
    if (!price || labels.at(-1) > date || (drawn && closes.data.at(-1) === price)) return false

    if (!drawn) labels.push(date)
    closes.data[labels.length - 1] = price
    if (closes.candles) {
      const open = drawn ? closes.candles.at(-1)[0] : null
      closes.candles[labels.length - 1] = [open, known(low), known(high)]
    }
    const { rising, falling } = closes.trends
    Object.assign(closes, Number(price) < Number(closes.data[0]) ? falling : rising)
    return true
  }

  // By the key of each line, for a chart of several amounts.
  #endLinesOn(date, amounts) {
    const { labels, datasets } = this.chart.data
    if (labels.at(-1) > date) return false

    if (labels.at(-1) !== date) labels.push(date)
    const last = labels.length - 1
    if (datasets.every(({ key, data }) => data[last] === amounts[key])) return false

    datasets.forEach(({ key, data }) => { data[last] = amounts[key] })
    return true
  }

  get #closes() {
    return this.chart.data.datasets.find(dataset => !dataset.overlay)
  }

  chooseType({ currentTarget: { value } }) {
    keepType(value)
    this.#choose(value)
    this.#say(null)
    if (this.chart) this.#showType()
  }

  async #showType() {
    if (this.#asCandles && !hasCandles(this.chart.data)) await this.#loadCandles()
    if (!this.chart) return

    this.#drawType(this.chart.options, this.chart.data)
    this.chart.update()
    window.dispatchEvent(new CustomEvent("price-chart:ready"))
  }

  #drawType(options, data) {
    showCandles(options, this.#asCandles && hasCandles(data), this.candleWordsValue)
  }

  async #loadCandles() {
    this.#say("loading")
    this.#candlesOnTheWay ??= this.#fetchCandles(this.#dataRequest.signal)
    const data = await this.#candlesOnTheWay
    this.#candlesOnTheWay = null
    if (!data || !this.chart) return

    this.chart.data.labels = data.labels
    this.chart.data.datasets.splice(0, 1, ...data.datasets)
    this.#endWithLivePoint()
  }

  #choose(type) {
    this.#asCandles = type === "candles"
    this.typeTargets.forEach((button) => {
      const chosen = (button.value === "candles") === this.#asCandles
      button.classList.toggle("active", chosen)
      button.setAttribute("aria-pressed", chosen)
    })
  }

  #say(words) {
    if (this.hasCandleStatusTarget) this.candleStatusTarget.textContent = this.candleWordsValue[words] ?? ""
  }

  // What a candle covers changes with the zoom and the width of the chart.
  #note = { id: "candleNote", afterUpdate: ({ candles }) => this.#noteSpan(candles?.span) }

  #noteSpan(span) {
    if (!this.hasCandleNoteTarget) return

    this.candleNoteTarget.hidden = !span
    if (span) this.candleSpanTarget.textContent = this.candleWordsValue[span]
  }

  // By the toggle of a line that starts hidden, drawn or taken off.
  showLine(toggle, shown) {
    this.#shownLines.set(toggle, shown)
    if (!this.chart) return

    this.#showLines()
    this.chart.update()
  }

  #showLines() {
    this.chart.data.datasets.forEach((dataset, index) => {
      if (this.#shownLines.has(dataset.toggle)) this.chart.setDatasetVisibility(index, this.#shownLines.get(dataset.toggle))
    })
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
    if (this.zoomTarget.contains(document.activeElement)) this.zoomTarget.focus()
    this.chart.resetZoom()
    window.dispatchEvent(new CustomEvent("price-chart:zoom-reset"))
  }

  disconnect() {
    this.#dataRequest?.abort()
    this.chart?.destroy()
    this.chart = null
  }
}
