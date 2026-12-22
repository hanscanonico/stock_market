# frozen_string_literal: true

module Assets
  # How holding an asset for a number of years turned out, for every month end one could have started from.
  class HoldingPeriodsService
    include Callable
    include ArticleDataQueries

    MONTH_END_SQL = "DISTINCT ON (DATE_TRUNC('month', date)) date"

    Period = Data.define(:from, :to, :yearly)
    Row = Data.define(:years, :total, :losses, :worst, :median, :best) do
      def loss_share = losses * 100.0 / total
    end
    Result = Data.define(:first_month, :last_month, :rows)

    # +earlier+ holds the closes of older months; the asset carries them on from the last of these months.
    def initialize(symbol:, years:, earlier: {})
      @symbol = symbol
      @years = years
      @earlier = earlier
    end

    def call
      assets = find_assets([@symbol])
      cached("holding_periods", assets, @symbol, @years, @earlier) { compute(assets.first) }
    end

    private

    def compute(asset)
      closes = carried_on(asset ? month_closes(asset) : {})
      rows = @years.filter_map { |years| row(years, periods(closes, years)) }
      Result.new(first_month: closes.keys.first, last_month: closes.keys.last, rows: rows) if rows.any?
    end

    # The newest month is left out: only a bar of a later month proves that a month is over.
    def month_closes(asset)
      bars = asset.asset_values.reorder(Arel.sql("DATE_TRUNC('month', date), date DESC"))
      bars.pluck(Arel.sql(MONTH_END_SQL), :close)[...-1].to_h { |date, close| [date.beginning_of_month, close.to_f] }
    end

    def carried_on(closes)
      last_month, last_close = @earlier.max
      return @earlier.merge(closes) if last_month.nil?
      return @earlier unless closes.key?(last_month)

      scale = last_close / closes[last_month]
      @earlier.merge(closes.select { |month, _| month > last_month }.transform_values { |close| close * scale })
    end

    def periods(closes, years)
      closes.filter_map do |from, close|
        to = from >> (12 * years)
        Period.new(from: from, to: to, yearly: (((closes[to] / close)**(1.0 / years)) - 1) * 100) if closes[to]
      end
    end

    def row(years, periods)
      return if periods.empty?

      ranked = periods.sort_by(&:yearly)
      Row.new(years: years, total: ranked.size, losses: ranked.count { |period| period.yearly.negative? },
              worst: ranked.first, median: median(ranked.map(&:yearly)), best: ranked.last)
    end

    def median(sorted)
      (sorted[(sorted.size - 1) / 2] + sorted[sorted.size / 2]) / 2
    end
  end
end
