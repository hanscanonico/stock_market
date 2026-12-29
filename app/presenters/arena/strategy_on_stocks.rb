# frozen_string_literal: true

module Arena
  # One ready-made strategy on every US stock of the weekly study, and the stocks where it changed the most.
  class StrategyOnStocks
    SHOWN = 5

    Stock = Data.define(:symbol, :name, :value, :holding_value)
    Tally = Data.define(:total, :beat_pct)

    # Nil until most of the stocks are tested.
    def self.build(template)
      results = StockResult.tests.where(example_key: template.key).to_a
      new(results) if results.any?
    end

    # Counted by the database, for the pages that only quote it. Nil as above.
    def self.tally(template)
      figures = StockResult.tests.where(example_key: template.key).pick(Arel.star.count, StockResult::BEAT_PCT)
      Tally.new(*figures) if figures
    end

    # Without a stock that has changed its symbol since its test.
    def self.names(symbols) = Asset.where(symbol: symbols).to_h { |asset| [asset.symbol, asset.processed_name] }

    def initialize(results)
      @results = results
    end

    def total = @results.size
    def beat_pct = share(&:beat_holding?)
    def fell_less_pct = share(&:fell_less?)
    def lost_pct = share(&:lost?)
    def median = median_of(:final_value)
    def average = average_of(:final_value)
    def drop = median_of(:max_drawdown_pct)
    def invested_pct = median_of(:days_invested_pct)
    def closed_trades = median_of(:closed_trades_count)
    def holding_median = median_of(:holding_value)

    # Of all the trades closed, over every stock.
    def win_rate_pct
      closed = @results.sum(&:closed_trades_count)
      @results.sum(&:winning_trades_count) * 100.0 / closed if closed.positive?
    end

    def holding
      { median: holding_median, average: average_of(:holding_value), drop: median_of(:holding_max_drawdown_pct),
        lost_pct: share { |result| result.holding_value.round < Backtest::STAKE }, invested_pct: 100 }
    end

    # By how many times what holding made: where the strategy made more, and where it made less.
    def best = named(ranked.select(&:beat_holding?).first(SHOWN))
    def worst = named(ranked.reject(&:beat_holding?).last(SHOWN).reverse)

    private

    def ranked
      @ranked ||= @results.select { |result| names.key?(result.example_symbol) }
                          .sort_by { |result| [-result.final_value / result.holding_value, result.example_symbol] }
    end

    def names = @names ||= self.class.names(@results.map(&:example_symbol))

    def named(results)
      results.map do |result|
        Stock.new(symbol: result.example_symbol, name: names[result.example_symbol], value: result.final_value,
                  holding_value: result.holding_value)
      end
    end

    def median_of(field) = Median.of(@results.map(&field))
    def average_of(field) = @results.sum(&field) / total

    def share(&) = @results.count(&) * 100.0 / total
  end
end
