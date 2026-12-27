import { Controller } from "@hotwired/stimulus"

// Gives the time and the price of one point of a small chart: under the pointer, or where the arrow keys stand.
export default class extends Controller {
  static targets = ["box", "mark", "slider", "reading"]
  static values = { points: Array }

  point({ clientX }) {
    const { left, width } = this.boxTarget.getBoundingClientRect()
    const across = ((clientX - left) / width) * 100
    const distances = this.pointsValue.map(([place]) => Math.abs(place - across))
    this.show(distances.indexOf(Math.min(...distances)))
  }

  slide() {
    this.show(this.sliderTarget.valueAsNumber)
  }

  // A finger leaves the chart as soon as it is lifted, before anybody has read.
  leave({ pointerType }) {
    if (pointerType === "mouse") this.clear()
  }

  pressElsewhere({ target }) {
    if (!this.element.contains(target)) this.clear()
  }

  // The answer of the server has put the chart back as it draws it.
  refresh() {
    if (this.shown !== undefined) this.show(Math.min(this.shown, this.pointsValue.length - 1))
  }

  // The arrow keys start from the latest price, wherever the pointer was.
  clear() {
    this.shown = undefined
    this.read(this.pointsValue.length - 1)
    this.element.classList.remove("is-read")
  }

  show(index) {
    const [across, down] = this.pointsValue[index]
    this.shown = index
    this.markTarget.style.left = `${across}%`
    this.markTarget.style.setProperty("--down", `${down}%`)
    this.read(index)
    this.element.classList.add("is-read")
  }

  // A point has one text, or one for each reading target.
  read(index) {
    const texts = [this.pointsValue[index][2]].flat()
    this.sliderTarget.value = index
    this.sliderTarget.setAttribute("aria-valuetext", texts.join(" · "))
    this.readingTargets.forEach((target, i) => { target.textContent = texts[i] })
  }
}
