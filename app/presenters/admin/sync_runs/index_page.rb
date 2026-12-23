# frozen_string_literal: true

module Admin
  module SyncRuns
    # Summary strip only; the paginated run list is built in the controller.
    class IndexPage
      STALE_THRESHOLD = 25.hours
      FAILURE_COUNT_WINDOW = 24.hours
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

      def recent_failure_count
        @recent_failure_count ||= AssetSyncAttempt.status_failed.where(created_at: FAILURE_COUNT_WINDOW.ago..).count
      end

      def stale_assets
        @stale_assets ||= stale_scope.order(Arel.sql("last_synced_at ASC NULLS FIRST")).limit(STALE_ASSETS_LIMIT).to_a
      end

      def stale_asset_count
        @stale_asset_count ||= stale_scope.count
      end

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
        Asset.tracked.where(last_synced_at: [nil, ...STALE_THRESHOLD.ago])
      end
    end
  end
end
