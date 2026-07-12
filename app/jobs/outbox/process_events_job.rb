# frozen_string_literal: true

module Outbox
  # Drains the transactional outbox: for each unprocessed event it runs the
  # matching reaction and stamps the event processed. Runs on a schedule and
  # re-enqueues itself while a full batch remains, so an overnight sync's backlog
  # clears promptly. One event's failure is isolated so the rest still drain.
  class ProcessEventsJob < ApplicationJob
    queue_as :maintenance

    BATCH_SIZE = 200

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

    def handle(event)
      case event.event_type
      when OutboxEvent::ASSET_DATA_UPDATED
        asset = Asset.find_by(id: event.aggregate_id)
        Indicators::SnapshotProjectionService.call(asset: asset) if asset
      end
      event.mark_processed!
    end
  end
end
