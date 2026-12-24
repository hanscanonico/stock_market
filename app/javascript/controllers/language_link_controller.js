import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  follow() {
    this.element.search = window.location.search
  }
}
