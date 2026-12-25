# frozen_string_literal: true

module Articles
  # The RSI of some markets at their last closes, and where it would stand if the day ended at the current price.
  class RsiStates
    attr_reader :list

    def self.build(symbols:) = new(symbols)

    def initialize(symbols)
      @symbols = symbols
      @list = LiveQuotes::PriceList.new(Asset.where(symbol: symbols), extended_hours: false)
    end

    def markets = @markets ||= @symbols.filter_map { |symbol| RsiSignalsService.call(symbol: symbol) }
    def asset_of(market) = @list.prices.map(&:asset).find { |asset| asset.symbol == market.series.symbol }
    def last_date = markets.map(&:as_of).max

    # Nil once the last close is the newest price.
    def value_now(asset)
      day = @list.price_of(asset)&.day_in_progress
      market = markets.find { |known| known.series.symbol == asset.symbol } if day
      market&.value_after(*day.days.map { it.close.to_f })
    end
  end
end
