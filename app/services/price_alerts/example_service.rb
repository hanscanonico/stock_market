# frozen_string_literal: true

module PriceAlerts
  # The last three months of a share that visitors know, for the home page to show what an alert on a price does.
  class ExampleService
    include Callable
    include CachedUntilStockSync

    SESSIONS = 64
    # Among this many of the most traded ones.
    KNOWN = 20

    Result = Data.define(:asset_id, :bars)

    def call
      cache_until_stock_sync("price_alert_example") { shares.lazy.filter_map { |share| example(share) }.first }
    end

    private

    def shares = Assets::UsSession.new.stocks.most_traded_first.limit(KNOWN)

    # A dividend lowers the closes before it, so an older price isn't the one that an alert would have met.
    def example(share)
      bars = share.asset_values.recent.limit(SESSIONS).pluck(:date, :low, :high, :close, :dividends).reverse
      return if bars.size < SESSIONS || bars.drop(1).any? { |bar| bar.last.to_f.positive? }

      Result.new(asset_id: share.id, bars: bars.map { |bar| bar.first(4) })
    end
  end
end
