# frozen_string_literal: true

module Arena
  # One ready-made strategy on every US stock of the weekly study, and the stocks where it changed the most.
  class StrategyOnStocks
    SHOWN = 5

    Stock = Data.define(:symbol, :name, :value, :holding_value)

    # Nil until most of the stocks are tested.
    def self.build(template)
      results = StockResult.tests.where(example_key: template.key).to_a
      new(results) if results.any?
    end

    def initialize(results)
      @results = results
    end

    def total = @results.size
    def beat_pct = share(&:beat_holding?)
    def fell_less_pct = share(&:fell_less?)
    def median = Median.of(@results.map(&:final_value))
    def holding_median = Median.of(@results.map(&:holding_value))

    # By how many times what holding made: where the strategy made more, and where it made less.
    def best = named(ranked.select(&:beat_holding?).first(SHOWN))
    def worst = named(ranked.reject(&:beat_holding?).last(SHOWN).reverse)

    private

    def ranked
      @ranked ||= @results.sort_by { |result| [-result.final_value / result.holding_value, result.example_symbol] }
    end

    def named(results)
      assets = Asset.where(symbol: results.map(&:example_symbol)).index_by(&:symbol)
      results.map do |result|
        Stock.new(symbol: result.example_symbol, name: assets.fetch(result.example_symbol).processed_name,
                  value: result.final_value, holding_value: result.holding_value)
      end
    end

    def share(&) = @results.count(&) * 100.0 / total
  end
end
