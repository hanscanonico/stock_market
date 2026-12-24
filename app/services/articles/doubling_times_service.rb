# frozen_string_literal: true

module Articles
  # Years until an index first closes at twice its level, from the first close of every month.
  class DoublingTimesService
    include Callable
    include ArticleDataQueries

    # Years, or nil for +typical+ until more than half of the starts have doubled.
    Spread = Data.define(:fastest, :typical, :slowest, :unfinished)
    Result = Data.define(:series, :first_start, :as_of, :yearly_return, :overall, :decades) do
      def rule_years = 72 / yearly_return
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("doubling_times", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = closes_since_last_hole(asset)
      waits = month_starts(bars).to_h { |start| [start.first, wait(bars, start)] }
      overall = spread(waits.values) if waits.any?
      return unless overall&.typical

      Result.new(series: series_for(asset), first_start: waits.keys.first, as_of: bars.last.first, overall: overall,
                 yearly_return: yearly_return(bars, waits.keys.first), decades: decades(waits))
    end

    def decades(waits)
      waits.group_by { |date, _| date.year / 10 * 10 }.transform_values { |pairs| spread(pairs.map(&:last)) }
    end

    def wait(bars, start)
      date, close = start
      first_after = bars.bsearch_index { |bar| bar.first > date } || bars.size
      doubled = bars.drop(first_after).find { |_, later| later >= 2 * close }
      doubled ? (doubled.first - date) / 365.25 : Float::INFINITY
    end

    def spread(waits)
      done = waits.select(&:finite?)
      typical = Median.of(waits)
      Spread.new(fastest: done.min, slowest: done.max, unfinished: waits.size - done.size,
                 typical: typical.finite? ? typical : nil)
    end

    def yearly_return(bars, from)
      start = bars.find { |date, _| date == from }
      annualized_percent(bars.last.last / start.last, from, bars.last.first)
    end
  end
end
