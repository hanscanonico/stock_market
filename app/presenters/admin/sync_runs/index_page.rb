# frozen_string_literal: true

module Admin
  module SyncRuns
    # Read-side assembly for the sync-runs dashboard summary strip: stalled runs,
    # the latest failures, and how many assets have drifted past the freshness
    # threshold. The paginated run list itself is built in the controller.
    class IndexPage
      STALE_THRESHOLD = 25.hours
      RECENT_FAILURES_LIMIT = 15
      STALE_ASSETS_LIMIT = 20

      def self.build(...)
        new(...)
      end

      def stalled_runs
        @stalled_runs ||= AssetSyncRun.stalled.recent.to_a
      end

      def recent_failures
        @recent_failures ||= AssetSyncAttempt.status_failed.recent.limit(RECENT_FAILURES_LIMIT).includes(:asset).to_a
      end

      def stale_assets
        @stale_assets ||= stale_scope.order(Arel.sql("last_synced_at ASC NULLS FIRST")).limit(STALE_ASSETS_LIMIT).to_a
      end

      def stale_asset_count
        @stale_asset_count ||= stale_scope.count
      end

      # Derived-projection health: how many indicator snapshots exist, through
      # what date, and how much of the outbox is still waiting to be projected.
      def snapshot_count
        @snapshot_count ||= IndicatorSnapshot.count
      end

      def snapshot_latest_date
        @snapshot_latest_date ||= IndicatorSnapshot.maximum(:date)
      end

      def unprocessed_outbox_count
        @unprocessed_outbox_count ||= OutboxEvent.unprocessed.count
      end

      private

      def stale_scope
        Asset.where(last_synced_at: ...STALE_THRESHOLD.ago).or(Asset.where(last_synced_at: nil))
      end
    end
  end
end
