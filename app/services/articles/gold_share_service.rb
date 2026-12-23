# frozen_string_literal: true

module Articles
  # Stocks alone, against the same stocks with a tenth in gold, put back to a tenth at each year's last close.
  class GoldShareService
    include Callable
    include YearlyMixes

    STOCKS = 0.9

    Row = Data.define(:year, :stocks_alone, :with_gold) do
      def mixes = [stocks_alone, with_gold]
    end
    # Both counts compare the figures as the table rounds them, so a reader finds the same ones.
    Result = Data.define(:stocks, :gold, :last_year, :rows) do
      def smaller_falls = rows.count { |row| row.with_gold.worst_fall.round(1) < row.stocks_alone.worst_fall.round(1) }

      def higher_returns
        rows.count { |row| row.with_gold.yearly_return.round(1) > row.stocks_alone.yearly_return.round(1) }
      end
    end

    def initialize(stocks:, gold:)
      @symbols = [stocks, gold]
    end

    def call
      assets = find_assets(@symbols)
      cached("gold_share", assets, *@symbols) { compute(assets) } if assets.size == 2
    end

    private

    def compute(assets)
      starts = years_held_by_start(assets)
      return if starts.empty?

      Result.new(stocks: series_for(assets.first), gold: series_for(assets.last),
                 last_year: starts.values.first.keys.last,
                 rows: starts.map { |year, years| row(year, years) })
    end

    def row(year, years) = Row.new(year: year, stocks_alone: untouched(years, 1), with_gold: rebalanced(years, STOCKS))
  end
end
