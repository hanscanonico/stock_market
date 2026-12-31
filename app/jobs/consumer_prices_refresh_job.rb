# frozen_string_literal: true

# Asks the BLS each day for the month of consumer prices it is due to publish, and says when none comes (ADR 0052).
class ConsumerPricesRefreshJob < ApplicationJob
  include HealthAlerting

  queue_as :imports
  # A second run during the first fill would spend ten more of the 25 requests a day.
  limits_concurrency key: "consumer_prices_refresh", duration: 15.minutes, on_conflict: :discard

  # Each month comes out about a month after the one before.
  STALE_AFTER = 2.months
  # Past the API's daily limit a first fill waits for the next day.
  EMPTY_FOR = 3.days
  FIRST_TRY = "consumer_prices/first_try"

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
    return check_still_empty unless newest
    return if newest.created_at > STALE_AFTER.ago

    alert("no new month of US consumer prices in #{STALE_AFTER.inspect}", extra: { newest: newest.month.iso8601 })
  end

  def check_still_empty
    first_try = Rails.cache.fetch(FIRST_TRY, expires_in: 30.days) { Time.current }
    return if first_try > EMPTY_FOR.ago

    alert("no US consumer prices stored #{EMPTY_FOR.inspect} after the first try",
          extra: { first_try: first_try.iso8601 })
  end
end
