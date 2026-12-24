import { Controller } from "@hotwired/stimulus"

// Turns notifications on or off for the browser that shows the page, and says which of the two it is.
export default class extends Controller {
  static targets = ["state", "failure", "field", "subscribe", "endpoint", "unsubscribe"]
  static values = { worker: String, key: String, endpoints: Array }

  async connect() {
    await this.refresh()
    this.element.hidden = false
  }

  async refresh() {
    const current = await this.currentState()
    this.stateTargets.forEach((state) => { state.hidden = state.dataset.state !== current })
  }

  async currentState() {
    if (!("serviceWorker" in navigator && "PushManager" in window && "Notification" in window)) return "unsupported"
    if (Notification.permission === "denied") return "blocked"

    const subscription = await this.subscription()
    return subscription && this.endpointsValue.includes(subscription.endpoint) ? "on" : "off"
  }

  async subscription() {
    return (await navigator.serviceWorker.getRegistration())?.pushManager.getSubscription()
  }

  // The permission comes first: Safari only asks right after the click.
  async turnOn({ currentTarget: button }) {
    button.disabled = true
    this.failureTarget.hidden = true
    try {
      if (await Notification.requestPermission() !== "granted") return await this.refresh()

      const { endpoint, keys } = (await this.subscribe()).toJSON()
      const values = { endpoint, ...keys }
      this.fieldTargets.forEach((field) => { field.value = values[field.dataset.name] })
      this.subscribeTarget.requestSubmit()
    } catch {
      this.failureTarget.hidden = false
    } finally {
      button.disabled = false
    }
  }

  // One left by another account, or made with a former key, would be refused.
  async subscribe() {
    await navigator.serviceWorker.register(this.workerValue)
    const { pushManager } = await navigator.serviceWorker.ready
    await (await pushManager.getSubscription())?.unsubscribe()
    return pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: this.keyValue })
  }

  async turnOff() {
    const subscription = await this.subscription()
    this.endpointTarget.value = subscription.endpoint
    await subscription.unsubscribe()
    this.unsubscribeTarget.requestSubmit()
  }
}
