# frozen_string_literal: true

module Articles
  # The same yearly sum in one index, bought at different moments of each year.
  class YearlyPurchasesService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    MONTHLY = 100
    YEARLY = MONTHLY * 12

    Result = Data.define(:series, :first_year, :last_year, :values) do
      def paid = (last_year - first_year + 1) * YEARLY
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("yearly_purchases", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      ends = month_ends(bars)
      years = last_run(bars.group_by { |date, _| date.year }.select { |year, closes| whole?(year, closes, ends) })
      return if years.empty?

      last_close = ends[Date.new(years.keys.last, 12)]
      Result.new(series: series_for(asset), first_year: years.keys.first, last_year: years.keys.last,
                 values: shares(years.values).transform_values { |count| count * last_close })
    end

    def whole?(year, closes, ends)
      closes.first.first.yday <= START_TOLERANCE_DAYS && closes.uniq { |date, _| date.month }.size == 12 &&
        ends.key?(Date.new(year, 12))
    end

    def last_run(years)
      years.to_a.slice_when { |(year, _), (following, _)| following > year + 1 }.to_a.last.to_h
    end

    def shares(years)
      years.map { |closes| shares_of_year(closes) }.reduce { |total, year| total.merge(year) { |_, a, b| a + b } }
    end

    # From the best moment to the worst one.
    def shares_of_year(closes)
      lowest, highest = closes.map(&:last).minmax
      month_starts = closes.uniq { |date, _| date.month }.map(&:last)
      { lowest: YEARLY / lowest, first: YEARLY / month_starts.first,
        monthly: month_starts.sum { |close| MONTHLY / close }, highest: YEARLY / highest }
    end
  end
end
