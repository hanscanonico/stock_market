import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["canvas"]
  static values = { 
    data: Object,
    type: String,
    options: Object
  }

  async connect() {
    await this.loadZoomPlugin()
    this.createChart()
  }

  async loadZoomPlugin() {
    // Dynamically import and register the zoom plugin
    const zoomPlugin = await import("chartjs-plugin-zoom")
    if (window.Chart && zoomPlugin.default) {
      window.Chart.register(zoomPlugin.default)
    }
  }

  createChart() {
    const ctx = this.canvasTarget.getContext('2d')
    
    this.chart = new window.Chart(ctx, {
      type: this.typeValue || 'line',
      data: this.dataValue,
      options: this.optionsValue || {
        responsive: true,
        plugins: {
          title: {
            display: true,
            text: 'Chart Data'
          }
        },
        scales: {
          y: {
            beginAtZero: true
          }
        }
      }
    })
  }

  updateChart() {
    if (this.chart && this.dataValue) {
      this.chart.data = this.dataValue
      this.chart.update()
    }
  }

  dataValueChanged() {
    if (this.chart) {
      this.updateChart()
    }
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
