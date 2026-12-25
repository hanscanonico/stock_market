import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  select({ params: { startDate, endDate } }) {
    this.element.elements.start_date.value = startDate
    this.element.elements.end_date.value = endDate
  }
}
