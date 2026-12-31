# frozen_string_literal: true

# Asks the BLS each day for the month of consumer prices it is due to publish, and says when none comes (ADR 0052).
class ConsumerPricesRefreshJob < ApplicationJob
  include HealthAlerting

  queue_as :imports

  # Each month comes out about a month after the one before.
  STALE_AFTER = 2.months

  def perform
    stored = ConsumerPrices::RefreshService.call
    Rails.logger.info("ConsumerPricesRefreshJob: #{stored} months stored") if stored.positive?
  rescue ConsumerPrices::RefreshService::FetchError => e
    Rails.logger.warn("ConsumerPricesRefreshJob: #{e.message}")
  ensure
    check_newest_month
  end

  private

  def check_newest_month
    newest = ConsumerPrice.where(series_id: ConsumerPrices::RefreshService::SERIES_ID).order(:month).last
    return if newest && newest.created_at > STALE_AFTER.ago

    alert("no new month of US consumer prices in #{STALE_AFTER.inspect}", extra: { newest: newest&.month&.iso8601 })
  end
end
