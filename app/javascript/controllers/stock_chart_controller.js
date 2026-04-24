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
    await this.loadZoomPlugin()
    if (!this.element.isConnected) return
    this.createChart()
    this.#flushPendingDatasets()
  }

  async loadZoomPlugin() {
    // Hammer.js must be loaded first — chartjs-plugin-zoom uses window.Hammer for pan support
    await import("hammerjs")
    const zoomPlugin = await import("chartjs-plugin-zoom")
    if (window.Chart && zoomPlugin.default) {
      window.Chart.register(zoomPlugin.default)
    }
  }

  createChart() {
    const ctx = this.canvasTarget.getContext('2d')
    const options = this.optionsValue || {}

    // Hide SMA datasets from the chart legend when unchecked — the SMA controls already show color dots
    if (options.plugins?.legend) {
      options.plugins.legend.labels = options.plugins.legend.labels || {}
      options.plugins.legend.labels.filter = (item) => {
        if (item.text?.startsWith('SMA')) return !item.hidden
        return true
      }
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

  toggleSma(event) {
    const label = event.currentTarget.dataset.smaLabel
    if (!this.chart) return
    const index = this.chart.data.datasets.findIndex(d => d.label === label)
    if (index !== -1) {
      this.chart.setDatasetVisibility(index, !this.chart.isDatasetVisible(index))
      this.chart.update()
    }
  }

  resetZoom() {
    if (this.chart) {
      this.chart.resetZoom()
    }
  }

  disconnect() {
    if (this.chart) {
      this.chart.destroy()
    }
  }
}
