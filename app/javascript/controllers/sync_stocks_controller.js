import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

export default class extends Controller {
  static targets = ["button", "toast", "syncButton"]
  static values = {
    syncUrl: String,
    syncSingleUrl: String
  }

  connect() {
    console.log("Sync stocks controller connected")
    this.syncing = false
    this.syncingSymbols = new Set() // Track individual symbol syncs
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

  async syncSingle(event) {
    const button = event.currentTarget
    const symbol = button.dataset.symbol
    const name = button.dataset.name
    const category = button.dataset.category

    if (this.syncingSymbols.has(symbol)) {
      console.log(`Sync already in progress for ${symbol}, skipping`)
      return
    }

    console.log(`🚀 Starting sync for ${symbol}...`)
    this.syncingSymbols.add(symbol)
    this.setSyncButtonLoading(button, true)

    try {
      const response = await fetch(this.syncSingleUrlValue, {
        method: "POST",
        headers: {
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content,
          "Content-Type": "application/json",
          "Accept": "application/json"
        },
        body: JSON.stringify({ symbol, name, category })
      })

      if (!response.ok) {
        throw new Error("Failed to start sync")
      }
      
      const result = await response.json()
      console.log(`✅ Sync queued for ${symbol}:`, result)
    } catch (error) {
      console.error(`❌ Sync error for ${symbol}:`, error)
      this.syncingSymbols.delete(symbol)
      this.setSyncButtonLoading(button, false)
      this.showToast(`Failed to start sync for ${symbol}. Please try again.`, "error")
    }
  }

  handleSyncEvent(data) {
    console.log("Handling event:", data.event)
    
    switch (data.event) {
      case "job_started":
        console.log("📊 Job started")
        if (data.symbol) {
          // Single stock import started
          console.log(`Single stock import started for ${data.symbol}`)
        } else {
          // Bulk sync started
          console.log("Bulk sync started")
        }
        break
      case "stock_updated":
        console.log(`📈 Stock ${data.stock_id} updated`)
        this.updateStockRow(data)
        break
      case "job_completed":
        if (data.symbol) {
          // Single stock import completed
          console.log(`✅ Single stock import completed for ${data.symbol}`)
          this.syncingSymbols.delete(data.symbol)
          this.updateStockRowAfterImport(data.symbol)
          this.showToast(`Successfully imported ${data.symbol}!`, "success")
        } else {
          // Bulk sync completed
          console.log(`✅ Job completed: ${data.updated_count}/${data.total_count}`)
          this.syncing = false
          this.setButtonLoading(false)
          this.showToast(
            `Stock sync completed successfully! Updated ${data.updated_count} of ${data.total_count} stocks.`,
            "success"
          )
        }
        break
      case "job_failed":
        if (data.symbol) {
          // Single stock import failed
          console.log(`❌ Single stock import failed for ${data.symbol}:`, data.error)
          this.syncingSymbols.delete(data.symbol)
          this.resetSyncButton(data.symbol)
          this.showToast(`Failed to import ${data.symbol}: ${data.error}`, "error")
        } else {
          // Bulk sync failed
          console.log("❌ Job failed:", data.error)
          this.syncing = false
          this.setButtonLoading(false)
          this.showToast(`Sync failed: ${data.error}`, "error")
        }
        break
      default:
        console.warn("Unknown event:", data.event)
    }
  }

  updateStockRow(data) {
    const stockId = data.stock_id
    const symbol = data.symbol
    
    // Try finding by stock_id first (for existing stocks), then by symbol (for newly imported)
    let row = stockId ? document.querySelector(`tr[data-stock-id="${stockId}"]`) : null
    if (!row && symbol) {
      row = document.querySelector(`tr[data-stock-symbol="${symbol}"]`)
    }
    if (!row) return

    const lastSyncedCell = row.querySelector(".last-synced")
    if (!lastSyncedCell) return

    const date = new Date(data.last_synced_at)
    const timeAgo = this.timeAgoInWords(date)

    if (timeAgo) {
      lastSyncedCell.innerHTML = `<span>${timeAgo} ago</span>`
    } else {
      lastSyncedCell.innerHTML = '<span class="text-muted">Never</span>'
    }

    // Update values count if provided
    if (data.stock_values_count !== undefined) {
      const valuesCountCell = row.querySelector(".values-count")
      if (valuesCountCell) {
        valuesCountCell.innerHTML = `<span>${this.formatNumber(data.stock_values_count)}</span>`
      }
    }
  }

  updateStockRowAfterImport(symbol) {
    const row = document.querySelector(`tr[data-stock-symbol="${symbol}"]`)
    if (!row) return

    // Find and reset the sync button - page needs reload to show Edit button
    // For now, just show a message that refresh is recommended
    const button = row.querySelector(".btn-sync-single")
    if (button) {
      button.disabled = false
      button.classList.remove("syncing")
      button.innerHTML = "✓ Imported"
      button.classList.add("imported")
      
      // Suggest refresh after a delay
      setTimeout(() => {
        this.showToast("Refresh the page to see updated data and edit options", "info")
      }, 2000)
    }
  }

  resetSyncButton(symbol) {
    const row = document.querySelector(`tr[data-stock-symbol="${symbol}"]`)
    if (!row) return

    const button = row.querySelector(".btn-sync-single")
    if (button) {
      button.disabled = false
      button.classList.remove("syncing")
      button.innerHTML = "Sync"
    }
  }

  setSyncButtonLoading(button, loading) {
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
      button.innerHTML = "Sync"
    }
  }

  formatNumber(num) {
    return num.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",")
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
      button.innerHTML = "Update All Synchronized Symbols"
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

