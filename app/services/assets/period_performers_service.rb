# frozen_string_literal: true

module Assets
  # The US stocks we follow that rose and fell the most over a finished month or year, and what each has done since.
  class PeriodPerformersService
    include Callable
    include CachedUntilStockSync

    # Companies bought or delisted before we listed our stocks are missing, so an older period would flatter.
    FIRST_MONTH = Date.new(2025, 1, 1)
    BENCHMARK = "^SP500TR"
    # The last session of a period is at most this many days before the next one.
    HOLIDAY_DAYS = 7

    Performer = Data.define(:symbol, :name, :change_percent, :change_since)
    Result = Data.define(:first_date, :last_date, :session_date, :compared, :risen, :median, :benchmark, :best, :worst)

    def self.years = (FIRST_MONTH.year..UsSession.new.last_finished_year.to_i).to_a

    def self.months
      last_month = UsSession.new.last_finished_month
      last_month ? (FIRST_MONTH..last_month).select { |date| date.day == 1 } : []
    end

    def initialize(dates:, limit: 20)
      @dates = dates
      @limit = limit
    end

    def call
      cache_until_stock_sync("period_performers", @dates.begin, @dates.end, @limit) do
        result if first_date && last_date
      end
    end

    private

    def result
      Result.new(first_date: first_date, last_date: last_date, session_date: session.date,
                 compared: performers.size, risen: performers.count { |performer| performer.change_percent.positive? },
                 median: median, benchmark: benchmark,
                 best: performers.select { |performer| performer.change_percent.positive? }
                                 .min_by(@limit) { |performer| [-performer.change_percent, performer.symbol] },
                 worst: performers.select { |performer| performer.change_percent.negative? }
                                  .min_by(@limit) { |performer| [performer.change_percent, performer.symbol] })
    end

    def session
      @session ||= UsSession.new
    end

    def first_date = @first_date ||= last_session_before(@dates.begin)
    def last_date = @last_date ||= last_session_before(@dates.end + 1)

    def last_session_before(date)
      Value.where(asset_id: session.us_stocks.select(:id), date: (date - HOLIDAY_DAYS)...date).maximum(:date)
    end

    def performers
      @performers ||= compared_stocks.map { |stock, first, last| performer(stock, first, last) }
    end

    def compared_stocks
      @compared_stocks ||= begin
        first_closes = closes_on(first_date)
        last_closes = closes_on(last_date)
        session.us_stocks.where(id: ids_without_gap).filter_map do |stock|
          first = first_closes[stock.id]
          last = last_closes[stock.id]
          [stock, first, last] if first&.positive? && last && last >= UsSession::MIN_PRICE
        end
      end
    end

    # A gap can hide a merger or a split that only the closes after it are adjusted for.
    def ids_without_gap
      bars = Value.where(asset_id: session.us_stocks.select(:id), date: first_date..last_date).group(:asset_id).count
      usual = bars.values.tally.max_by { |count, stocks| [stocks, count] }&.first
      bars.select { |_id, count| count >= usual }.keys
    end

    def performer(stock, first, last)
      Performer.new(symbol: stock.symbol, name: stock.processed_name, change_percent: change(first, last).round(1),
                    change_since: (change(last, stock.current_price).round(1) if traded_since?(stock)))
    end

    def traded_since?(stock)
      stock.current_price_date == session.date && session.date > last_date
    end

    def closes_on(date)
      Value.where(asset_id: session.us_stocks.select(:id), date: date).pluck(:asset_id, :close).to_h
    end

    def change(first, last)
      PriceChange.new(first_price: first, last_price: last).percent_change
    end

    def median
      sorted = compared_stocks.map { |_stock, first, last| change(first, last) }.sort
      middle = sorted[((sorted.size - 1) / 2)..(sorted.size / 2)]
      (middle.sum / middle.size).round(1) if sorted.any?
    end

    def benchmark
      closes = Value.where(asset_id: Asset.where(symbol: BENCHMARK).select(:id), date: [first_date, last_date])
                    .order(:date).pluck(:close)
      change(*closes).round(1) if closes.size == 2
    end
  end
end
