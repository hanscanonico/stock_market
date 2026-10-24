# frozen_string_literal: true

module Outbox
  # One drain at a time: the schedule and the self-reenqueue would otherwise read the same oldest rows
  # and project an asset twice. See docs/adr/0002-indicator-projection.md.
  class ProcessEventsJob < ApplicationJob
    queue_as :maintenance

    BATCH_SIZE = 200
    # Must exceed the worst-case time to drain one BATCH_SIZE batch of snapshot
    # projections, or the semaphore expires while a drain is still running.
    CONCURRENCY_DURATION = 30.minutes

    limits_concurrency key: "outbox_drain", duration: CONCURRENCY_DURATION

    def perform
      attempted = 0
      processed = 0
      OutboxEvent.unprocessed.limit(BATCH_SIZE).each do |event|
        attempted += 1
        handle(event)
        processed += 1
      rescue StandardError => e
        Rails.logger.error("Outbox::ProcessEventsJob event=#{event.id} failed: #{e.message}")
        Sentry.capture_exception(e, extra: { event_id: event.id }) if Sentry.initialized?
      end

      self.class.perform_later if attempted >= BATCH_SIZE && processed.positive?
    end

    private

    # The lock re-reads processed_at so an event another drain claimed between
    # the batch read and here is skipped rather than projected twice.
    def handle(event)
      event.with_lock do
        return if event.processed_at

        react_to(event)
        event.mark_processed!
      end
    end

    def react_to(event)
      case event.event_type
      when OutboxEvent::ASSET_DATA_UPDATED
        asset = Asset.find_by(id: event.aggregate_id)
        Indicators::SnapshotProjectionService.call(asset: asset) if asset
      end
    end
  end
end
