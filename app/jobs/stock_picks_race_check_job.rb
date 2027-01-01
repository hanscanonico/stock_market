# frozen_string_literal: true

# The coming race's lists from mid-December, until config/stock_picks_races.yml has them (ADR 0060). The members the
# rules rank are Sp500CheckJob's to watch.
class StockPicksRaceCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  LISTS_FROM = 15

  def perform
    today = Date.current
    coming = today.year + 1
    return unless today.month == 12 && today.day >= LISTS_FROM && !StockPicksRaces.race?(coming)

    alert("the stock picks race needs the lists of #{coming}", extra: { file: StockPicksRaces::FILE.basename.to_s })
  end
end
