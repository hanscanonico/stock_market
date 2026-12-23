# frozen_string_literal: true

module Articles
  # A 60/40 mix put back to its target at each year's last close, against the same mix left alone.
  class RebalancingService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    STOCKS = 0.6
    MIN_YEARS = 5

    Mix = Data.define(:yearly_return, :worst_fall)
    Row = Data.define(:year, :rebalanced, :untouched)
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
      years = full_years(shared_days(assets))
      starts = years.keys[..-MIN_YEARS]
      return if starts.blank?

      Result.new(stocks: series_for(assets.first), bonds: series_for(assets.last), last_year: years.keys.last,
                 rows: starts.map { |year| row(years.select { |later, _| later >= year }) },
                 final_stocks: final_stocks(years.values))
    end

    def shared_days(assets)
      stocks, bonds = assets.map { |asset| closes_since_last_hole(asset).to_h }
      days = stocks.filter_map { |date, close| [date, [close, bonds[date]]] if bonds.key?(date) }
      contiguous_segments(days).last || []
    end

    # Each year's days, from the last close of the year before. Only the last run of years without a gap.
    def full_years(days)
      ends = month_ends(days).keys.select { |month| month.month == 12 }.map(&:year)
      run = ends.slice_when { |year, following| following > year + 1 }.to_a.last || []
      by_year = days.group_by { |date, _| date.year }
      run.each_cons(2).to_h { |before, year| [year, [by_year[before].last, *by_year[year]]] }
    end

    def row(years)
      Row.new(year: years.keys.first, rebalanced: mix(rebalanced(years.values), years.size),
              untouched: mix(growth(years.values.flatten(1)), years.size))
    end

    def rebalanced(years)
      value = 1.0
      years.flat_map { |days| growth(days).map { |change| value * change }.tap { |values| value = values.last } }
    end

    # What a mix bought at the first close is worth each day.
    def growth(days)
      stock, bond = days.first.last
      days.map { |_, (stock_now, bond_now)| (STOCKS * stock_now / stock) + ((1 - STOCKS) * bond_now / bond) }
    end

    def mix(values, years)
      Mix.new(yearly_return: change_percent(1, values.last**(1.0 / years)), worst_fall: worst_fall(values))
    end

    def worst_fall(values)
      peak = 0
      values.map { |value| -change_percent(peak = [peak, value].max, value) }.max
    end

    def final_stocks(years)
      days = years.flatten(1)
      100 * STOCKS * days.last.last.first / days.first.last.first / growth(days).last
    end
  end
end
