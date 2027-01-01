# frozen_string_literal: true

# From mid-December, until the coming year's race has its lists and the S&P 500's members at the year's end (ADR 0060).
class StockPicksRaceCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  def perform
    year = Date.current.year
    missing = [("the lists of #{year + 1}" unless StockPicksRaces.race?(year + 1)),
               ("the members at the end of #{year}" if StockPicksRaces.members_year < year)].compact
    return if missing.empty?

    alert("the stock picks race needs #{missing.join(' and ')}", extra: { file: StockPicksRaces::FILE.basename.to_s })
  end
end
