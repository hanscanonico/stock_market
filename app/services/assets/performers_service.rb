# frozen_string_literal: true

module Assets
  # The US stocks we follow that rose and fell the most since the start of the year, in a month and in a year.
  class PerformersService
    include Callable
    include CachedRead

    # Labels of ReturnsStripService::WINDOWS, so that a stock shows the same return here and on its own page.
    PERIODS = { year_to_date: "YTD", month: "1M", year: "1Y" }.freeze
    # A stock whose last close is older than this at the start of a period wasn't trading then.
    MAX_START_AGE = 10

    Period = Data.define(:key, :compared, :best, :worst)
    Result = Data.define(:session_date, :periods)
    # Part of the cache key: an entry stored before a deploy that changes these members can't be read back.
    CACHED_SHAPE = [MoversService::Mover, Period, Result].map(&:members).freeze

    def initialize(limit: 10, today: Date.current)
      @limit = limit
      @today = today
    end

    def call
      cache_read("performers", UsSession.last_sync_finished_at&.to_i, @today, @limit, CACHED_SHAPE,
                 skip_store_if: ->(_result) { UsSession.syncing? }) do
        Result.new(session_date: session.date, periods: session.date ? periods : [])
      end
    end

    private

    def session
      @session ||= UsSession.new
    end

    def stocks
      @stocks ||= session.stocks.to_a
    end

    def periods
      PERIODS.map do |key, label|
        movers = movers_since(start_of(key, label))
        Period.new(key: key, compared: movers.size,
                   best: movers.select { |mover| mover.change_percent.positive? }
                               .min_by(@limit) { |mover| [-mover.change_percent, mover.symbol] },
                   worst: movers.select { |mover| mover.change_percent.negative? }
                                .min_by(@limit) { |mover| [mover.change_percent, mover.symbol] })
      end
    end

    # In the first days of January the newest session is still last year's, and so is the ranking.
    def start_of(key, label)
      window = ReturnsStripService::WINDOWS.find { |candidate| candidate[:label] == label }
      window[:anchor].call(key == :year_to_date ? session.date : @today)
    end

    def movers_since(start)
      return [] if start >= session.date

      closes = closes_at(start)
      stocks.filter_map do |stock|
        close = closes[stock.id]
        next unless close&.positive?

        change = PriceChange.new(first_price: close, last_price: stock.current_price).percent_change
        MoversService::Mover.new(symbol: stock.symbol, name: stock.processed_name, price: stock.current_price,
                                 change_percent: change.round(1))
      end
    end

    def closes_at(date)
      Value.where(asset_id: stocks.map(&:id), date: (date - MAX_START_AGE)..date)
           .order(:asset_id, date: :desc)
           .pluck(Arel.sql("DISTINCT ON (asset_id) asset_id"), :close).to_h
    end
  end
end
