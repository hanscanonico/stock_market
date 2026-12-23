# frozen_string_literal: true

module Assets
  # The US stocks we follow that rose and fell the most over a finished month or year, and what each has done since.
  class PeriodPerformersService
    include Callable
    include CachedUntilStockSync

    # Companies bought or delisted before we listed our stocks are missing, so an older period would flatter.
    FIRST_MONTH = Date.new(2025, 1, 1)
    BENCHMARK = "^SP500TR"

    Result = Data.define(:first_date, :last_date, :session_date, :compared, :risen, :median, :benchmark, :best, :worst)

    def self.years = (FIRST_MONTH.year..UsSession.new.last_finished_year.to_i).to_a
    def self.months = UsSession.new.finished_months(since: FIRST_MONTH)
    def self.quarters = UsSession.new.finished_quarters(since: FIRST_MONTH)

    def initialize(dates:, limit: 20)
      @dates = dates
      @limit = limit
    end

    def call
      cache_until_stock_sync("us_period_ranking", @dates.begin, @dates.end, @limit) do
        result if ranking.first_date && ranking.last_date
      end
    end

    private

    def result
      Result.new(first_date: ranking.first_date, last_date: ranking.last_date, session_date: session.date,
                 compared: ranking.performers.size, risen: ranking.risen, median: ranking.median,
                 benchmark: ranking.return_of(BENCHMARK), best: best, worst: worst)
    end

    def best
      ranking.performers.select { |performer| performer.change_percent.positive? }.first(@limit)
    end

    def worst
      ranking.performers.select { |performer| performer.change_percent.negative? }
             .min_by(@limit) { |performer| [performer.change_percent, performer.symbol] }
    end

    def session = @session ||= UsSession.new

    def ranking
      @ranking ||= PeriodRanking.new(stocks: session.us_stocks, session_date: session.date, dates: @dates,
                                     min_price: UsSession::MIN_PRICE)
    end
  end
end
