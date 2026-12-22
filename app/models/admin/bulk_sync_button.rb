# frozen_string_literal: true

module Admin
  # Names its category, as every open admin page receives the buttons that syncs broadcast.
  module BulkSyncButton
    def self.dom_id(category:, only_synced:)
      [only_synced ? "bulk_update_synced_button" : "bulk_sync_button", category.presence || "all"].join("_")
    end
  end
end
