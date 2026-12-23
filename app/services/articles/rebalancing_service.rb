# frozen_string_literal: true

module Articles
  # A 60/40 mix put back to its target at each year's last close, against the same mix left alone.
  class RebalancingService
    include Callable
    include YearlyMixes

    STOCKS = 0.6

    Row = Data.define(:year, :rebalanced, :untouched) do
      def mixes = [rebalanced, untouched]
    end
    Result = Data.define(:stocks, :bonds, :last_year, :rows, :final_stocks) do
      def higher_returns = rows.count { |row| row.untouched.yearly_return > row.rebalanced.yearly_return }

      def deeper_falls = rows.count { |row| row.untouched.worst_fall > row.rebalanced.worst_fall }
    end

    def initialize(stocks:, bonds:)
      @symbols = [stocks, bonds]
    end

    def call
      assets = find_assets(@symbols)
      cached("rebalancing", assets, *@symbols) { compute(assets) } if assets.size == 2
    end

    private

    def compute(assets)
      starts = years_held_by_start(assets)
      return if starts.empty?

      longest = starts.values.first
      Result.new(stocks: series_for(assets.first), bonds: series_for(assets.last), last_year: longest.keys.last,
                 rows: starts.map { |year, years| row(year, years) }, final_stocks: final_stocks(longest))
    end

    def row(year, years)
      Row.new(year: year, rebalanced: rebalanced(years, STOCKS), untouched: untouched(years, STOCKS))
    end

    def final_stocks(years)
      days = years.values.flatten(1)
      100 * STOCKS * days.last.last.first / days.first.last.first / growth(days, STOCKS).last
    end
  end
end
