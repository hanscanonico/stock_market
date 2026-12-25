import { Controller } from "@hotwired/stimulus"

// The settings of the chart come back in a frame of their own: this tells the price above them which currency it holds.
export default class extends Controller {
  static outlets = ["live-quotes"]
  static values = { code: String }

  liveQuotesOutletConnected(price) {
    price.convertTo(this.codeValue)
  }
}
