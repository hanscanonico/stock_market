# frozen_string_literal: true

# Each December, until the coming year's race has its lists in config/stock_picks_races.yml (ADR 0060).
class StockPicksRaceCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  def perform
    coming = Date.current.year + 1
    return if StockPicksRaces.race?(coming)

    alert("no stock picks race for #{coming} yet", extra: { file: StockPicksRaces::FILE.basename.to_s })
  end
end
