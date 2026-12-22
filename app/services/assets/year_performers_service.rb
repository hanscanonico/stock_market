# frozen_string_literal: true

module Assets
  # The US stocks we follow that rose and fell the most over a finished year, and what each has done since.
  class YearPerformersService
    include Callable
    include CachedRead

    # Companies bought or delisted before we listed our stocks are missing, so an older year would flatter.
    FIRST_YEAR = 2025
    BENCHMARK = "^SP500TR"
    # The last session of a year is at most this many days before January 1.
    HOLIDAY_DAYS = 7

    Performer = Data.define(:symbol, :name, :change_percent, :change_since)
    Result = Data.define(:first_date, :last_date, :session_date, :compared, :risen, :median, :benchmark, :best, :worst)
    # Part of the cache key: an entry stored before a deploy that changes these members can't be read back.
    CACHED_SHAPE = [Performer, Result].map(&:members).freeze

    # A year is finished once a sync that ran after it has brought its last session.
    def self.years
      (FIRST_YEAR...(UsSession.last_sync_finished_at&.year || FIRST_YEAR)).to_a
    end

    def initialize(year:, limit: 20)
      @year = year
      @limit = limit
    end

    def call
      cache_read("year_performers", UsSession.last_sync_finished_at&.to_i, @year, @limit, CACHED_SHAPE,
                 skip_store_if: ->(_result) { UsSession.syncing? }) do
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

    def first_date = @first_date ||= last_session_before(Date.new(@year, 1, 1))
    def last_date = @last_date ||= last_session_before(Date.new(@year + 1, 1, 1))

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
        session.us_stocks.filter_map do |stock|
          first = first_closes[stock.id]
          last = last_closes[stock.id]
          [stock, first, last] if first&.positive? && last && last >= UsSession::MIN_PRICE
        end
      end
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
