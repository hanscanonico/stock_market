# frozen_string_literal: true

module Assets
  # The day's biggest moves among US stocks, and the closes that beat every other close of the past year.
  class MoversService
    include Callable
    include CachedRead

    Mover = Data.define(:symbol, :name, :price, :change_percent)
    Ranking = Data.define(:movers, :total)
    Result = Data.define(:session_date, :rankings)
    # Part of the cache key: an entry stored before a deploy that changes these members can't be read back.
    CACHED_SHAPE = [Mover, Ranking, Result].map(&:members).freeze

    LOOKBACK_DAYS = 365
    # A newcomer's first weeks would all be "one-year" highs or lows.
    MIN_HISTORY_DAYS = 350
    # Below a dollar, one tick is a double-digit move.
    MIN_PRICE = 1

    def initialize(limit: 10)
      @limit = limit
    end

    def call
      cache_read("movers", last_sync_finished_at&.to_i, @limit, CACHED_SHAPE) do
        Result.new(session_date: session_date, rankings: session_date ? rankings : {})
      end
    end

    private

    def stocks
      Asset.by_type(:stock).where(currency: "USD")
    end

    # A sync in progress keeps the last complete lists: it moves the stocks to the new session one by one.
    def last_sync_finished_at
      AssetSyncRun.status_completed.where(category: ["stock", nil]).maximum(:finished_at)
    end

    # The date most stocks share, because a few are always ahead or behind.
    def session_date
      @session_date ||= stocks.where.not(current_price_date: nil).group(:current_price_date).count
                              .max_by { |date, count| [count, date] }&.first
    end

    def rankings
      rising = stocks_in_session.sort_by { |stock| [-stock.daily_change_percent, stock.symbol] }
      falling = stocks_in_session.sort_by { |stock| [stock.daily_change_percent, stock.symbol] }

      {
        gainers: ranking(rising.select { |stock| stock.daily_change_percent.positive? }),
        losers: ranking(falling.select { |stock| stock.daily_change_percent.negative? }),
        highs: ranking(rising.select { |stock| new_high?(stock) }),
        lows: ranking(falling.select { |stock| new_low?(stock) })
      }
    end

    def ranking(ordered)
      movers = ordered.first(@limit).map do |stock|
        Mover.new(symbol: stock.symbol, name: stock.processed_name, price: stock.current_price,
                  change_percent: stock.daily_change_percent)
      end
      Ranking.new(movers: movers, total: ordered.size)
    end

    def stocks_in_session
      @stocks_in_session ||= stocks.where(current_price_date: session_date).where(current_price: MIN_PRICE..)
                                   .where.not(daily_change_percent: nil).to_a
    end

    def new_high?(stock) = stock.current_price > past_year_range(stock).last

    def new_low?(stock) = stock.current_price < past_year_range(stock).first

    # Without a full year of closes, no price is below the lowest or above the highest.
    def past_year_range(stock)
      past_year_ranges.fetch(stock.id, [-Float::INFINITY, Float::INFINITY])
    end

    # { asset_id => [lowest close, highest close] }, leaving out the session itself.
    def past_year_ranges
      @past_year_ranges ||= Value.where(asset_id: stocks_in_session.map(&:id))
                                 .where(date: (session_date - LOOKBACK_DAYS)...session_date)
                                 .group(:asset_id)
                                 .having(Value.arel_table[:date].minimum.lteq(session_date - MIN_HISTORY_DAYS))
                                 .pluck(:asset_id, Value.arel_table[:close].minimum, Value.arel_table[:close].maximum)
                                 .to_h { |asset_id, *closes| [asset_id, closes] }
    end
  end
end
