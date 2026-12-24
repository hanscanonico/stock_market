# frozen_string_literal: true

module Assets
  # The day's biggest moves among US stocks, and the closes that beat every other close of the past year.
  class MoversService
    include Callable
    include CachedUntilStockSync

    Mover = Data.define(:symbol, :name, :price, :change_percent)
    Ranking = Data.define(:movers, :total)
    Result = Data.define(:session_date, :rankings)

    def initialize(limit: 10)
      @limit = limit
    end

    def call
      cache_until_stock_sync("one_session_movers", @limit) do
        Result.new(session_date: session_date, rankings: session_date ? rankings : {})
      end
    end

    private

    def session
      @session ||= UsSession.new
    end

    def session_date = session.date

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
      @stocks_in_session ||= begin
        stocks = session.stocks.where.not(daily_change_percent: nil).to_a
        ids = ids_without_gap(stocks)
        stocks.select { |stock| ids.include?(stock.id) }
      end
    end

    # The change of a stock that missed the session before covers several, and the gap can hide a split.
    def ids_without_gap(stocks)
      dates = Value.where(asset_id: stocks.map(&:id))
                   .where(date: (session_date - PeriodRanking::HOLIDAY_DAYS)...session_date)
                   .group(:asset_id).maximum(:date)
      session_before = dates.values.tally.max_by(&:last)&.first
      dates.select { |_id, date| date == session_before }.keys.to_set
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
                                 .where(date: (session_date - YearRange::LOOKBACK_DAYS)...session_date)
                                 .group(:asset_id)
                                 .having(Value.arel_table[:date].minimum.lteq(session_date - YearRange::MIN_HISTORY_DAYS))
                                 .pluck(:asset_id, Value.arel_table[:close].minimum, Value.arel_table[:close].maximum)
                                 .to_h { |asset_id, *closes| [asset_id, closes] }
    end
  end
end
