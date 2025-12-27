import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

export default class extends Controller {
  static targets = ["button", "toast"]
  static values = {
    syncUrl: String
  }

  connect() {
    console.log("Sync stocks controller connected")
    this.syncing = false
    this.subscribeToSyncChannel()
  }

  disconnect() {
    console.log("Sync stocks controller disconnected")
    if (this.subscription) {
      this.subscription.unsubscribe()
    }
    if (this.consumer) {
      this.consumer.disconnect()
    }
  }

  subscribeToSyncChannel() {
    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create("SyncChannel", {
      connected: () => {
        console.log("✅ Connected to SyncChannel")
      },
      disconnected: () => {
        console.log("❌ Disconnected from SyncChannel")
      },
      received: (data) => {
        console.log("📨 Received data from SyncChannel:", data)
        this.handleSyncEvent(data)
      }
    })
  }

  async sync() {
    if (this.syncing) {
      console.log("Sync already in progress, skipping")
      return
    }

    console.log("🚀 Starting sync...")
    this.syncing = true
    this.setButtonLoading(true)

    try {
      const response = await fetch(this.syncUrlValue, {
        method: "POST",
        headers: {
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content,
          "Content-Type": "application/json",
          "Accept": "application/json"
        }
      })

      if (!response.ok) {
        throw new Error("Failed to start sync")
      }
      
      const result = await response.json()
      console.log("✅ Sync queued:", result)
    } catch (error) {
      console.error("❌ Sync error:", error)
      this.syncing = false
      this.setButtonLoading(false)
      this.showToast("Failed to start sync. Please try again.", "error")
    }
  }

  handleSyncEvent(data) {
    console.log("Handling event:", data.event)
    
    switch (data.event) {
      case "job_started":
        console.log("📊 Job started")
        // Job started, button already in loading state
        break
      case "stock_updated":
        console.log(`📈 Stock ${data.stock_id} updated`)
        this.updateStockRow(data.stock_id, data.last_synced_at)
        break
      case "job_completed":
        console.log(`✅ Job completed: ${data.updated_count}/${data.total_count}`)
        this.syncing = false
        this.setButtonLoading(false)
        this.showToast(
          `Stock sync completed successfully! Updated ${data.updated_count} of ${data.total_count} stocks.`,
          "success"
        )
        break
      case "job_failed":
        console.log("❌ Job failed:", data.error)
        this.syncing = false
        this.setButtonLoading(false)
        this.showToast(`Sync failed: ${data.error}`, "error")
        break
      default:
        console.warn("Unknown event:", data.event)
    }
  }

  updateStockRow(stockId, lastSyncedAt) {
    const row = document.querySelector(`tr[data-stock-id="${stockId}"]`)
    if (!row) return

    const lastSyncedCell = row.querySelector(".last-synced")
    if (!lastSyncedCell) return

    const date = new Date(lastSyncedAt)
    const timeAgo = this.timeAgoInWords(date)

    if (timeAgo) {
      lastSyncedCell.innerHTML = `<span>${timeAgo} ago</span>`
    } else {
      lastSyncedCell.innerHTML = '<span class="text-muted">Never</span>'
    }
  }

  timeAgoInWords(date) {
    const seconds = Math.floor((new Date() - date) / 1000)

    if (seconds < 60) return "less than a minute"
    if (seconds < 3600) {
      const minutes = Math.floor(seconds / 60)
      return `${minutes} minute${minutes !== 1 ? "s" : ""}`
    }
    if (seconds < 86400) {
      const hours = Math.floor(seconds / 3600)
      return `${hours} hour${hours !== 1 ? "s" : ""}`
    }
    const days = Math.floor(seconds / 86400)
    return `${days} day${days !== 1 ? "s" : ""}`
  }

  setButtonLoading(loading) {
    if (!this.hasButtonTarget) return

    const button = this.buttonTarget
    if (loading) {
      button.disabled = true
      button.classList.add("syncing")
      button.innerHTML = `
        <span class="spinner"></span>
        <span>Syncing...</span>
      `
    } else {
      button.disabled = false
      button.classList.remove("syncing")
      button.innerHTML = "Sync all stocks"
    }
  }

  showToast(message, type = "success") {
    console.log(`🍞 Showing toast: ${type} - ${message}`)
    
    if (this.hasToastTarget) {
      const toastController = this.application.getControllerForElementAndIdentifier(
        this.toastTarget,
        "toast"
      )
      if (toastController) {
        console.log("Toast controller found, calling show()")
        toastController.show(message, type)
      } else {
        console.error("Toast controller not found!")
      }
    } else {
      console.error("Toast target not found!")
    }
  }
}

