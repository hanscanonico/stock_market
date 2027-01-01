# frozen_string_literal: true

# The coming race's lists from mid-December, then in early January the S&P 500's members at the year's end, until
# config/stock_picks_races.yml has them (ADR 0060).
class StockPicksRaceCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  LISTS_FROM = 15
  MEMBERS_DAYS = (2..15)

  def perform
    today = Date.current
    missing = lists_missing(today) || members_missing(today)
    alert("the stock picks race needs #{missing}", extra: { file: StockPicksRaces::FILE.basename.to_s }) if missing
  end

  private

  def lists_missing(today)
    coming = today.year + 1
    "the lists of #{coming}" if today.month == 12 && today.day >= LISTS_FROM && !StockPicksRaces.race?(coming)
  end

  def members_missing(today)
    ended = today.year - 1
    return unless today.month == 1 && MEMBERS_DAYS.cover?(today.day) && StockPicksRaces.members_year < ended

    "the members at the end of #{ended}"
  end
end
