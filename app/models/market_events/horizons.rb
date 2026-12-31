# frozen_string_literal: true

module MarketEvents
  # A week, a month, three months and a year, in sessions of the asset's market.
  Horizons = Data.define(:week, :month, :quarter, :year) do
    def self.for(asset)
      every_day = Asset::WEEKEND_TRADED_CATEGORIES.include?(asset.category)
      every_day ? new(week: 7, month: 30, quarter: 91, year: 365) : new(week: 5, month: 21, quarter: 63, year: 252)
    end

    def all = to_h.values
  end
end
