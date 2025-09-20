import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { 
    data: Object,
    type: String,
    options: Object
  }

  connect() {
    this.createChart()
  }

  createChart() {
    const ctx = this.element.getContext('2d')
    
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

  disconnect() {
    if (this.chart) {
      this.chart.destroy()
    }
  }
}
