import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  select(event) {
    event.preventDefault()

    const button = event.currentTarget
    const startDate = button.dataset.startDate
    const endDate = button.dataset.endDate

    // Find date inputs by name within the form
    const startDateInput = this.element.querySelector('input[name="start_date"]')
    const endDateInput = this.element.querySelector('input[name="end_date"]')

    if (startDateInput) {
      startDateInput.value = startDate || ""
    }
    if (endDateInput) {
      endDateInput.value = endDate || ""
    }
  }
}
