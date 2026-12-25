# frozen_string_literal: true

module Arena
  # The followed tests that would trade at a close less than half an hour away (ADR 0032), as
  # { [example key, symbol] => InstrumentPrice }.
  class UpcomingTradesService
    include Callable

    SOON = 30.minutes

    def call
      return {} if closing_soon.empty?

      SignalsNow.new(positions).trades.to_h do |position|
        [position.result.values_at(:example_key, :example_symbol), closing_soon[position.example_symbol]]
      end
    end

    private

    # { symbol => InstrumentPrice }. With the close of the day before still missing, a test would trade at that one.
    def closing_soon
      @closing_soon ||= begin
        assets = Asset.where(symbol: Follow.distinct.select(:example_symbol)).to_a
        prices = assets.any? ? LiveQuotes::NewestPricesService.call(assets).values : []
        soon = prices.select { |live| live.closes_within?(SOON) && live.close_before.nil? }
        soon.index_by { |live| live.asset.symbol }
      end
    end

    # A test that hasn't run on the last close can't say what this one brings.
    def positions
      tests = Backtest.single_asset_tests.without_series.with_last_trade.where(example_symbol: closing_soon.keys)
      tests.select { |test| test.data_through == closing_soon[test.example_symbol].asset.current_price_date }
           .map { |test| SignalsPage::Position.new(result: test, stance: Stance.after(test.last_trade)) }
    end
  end
end
