# frozen_string_literal: true

module Assets
  # The splits of the US stocks we follow, this year and the two before, newest first.
  class StockSplitsService
    include Callable
    include CachedRead

    YEARS = 3
    # The source has filed one split under two dates a day apart.
    REPEAT_DAYS = 7
    Event = Data.define(:symbol, :name, :date, :split, :change_percent)
    Result = Data.define(:session_date, :events)
    # Part of the cache key: an entry stored before a deploy that changes these members can't be read back.
    CACHED_SHAPE = [Event, Result, StockSplit].map(&:members).freeze

    CLOSE_BEFORE_SQL = Arel.sql(<<~SQL.squish)
      (SELECT before.close FROM asset_values before
       WHERE before.asset_id = asset_values.asset_id AND before.date < asset_values.date
       ORDER BY before.date DESC LIMIT 1)
    SQL

    def call
      cache_read("stock_splits", UsSession.last_sync_finished_at&.to_i, CACHED_SHAPE) do
        Result.new(session_date: session.date, events: session.date ? events : [])
      end
    end

    private

    def session
      @session ||= UsSession.new
    end

    def events
      stocks = session.stocks.index_by(&:id)
      found = split_bars(stocks.keys).filter_map do |asset_id, date, ratio, close, close_before|
        split = StockSplit.from_ratio(ratio)
        event(stocks.fetch(asset_id), date, split, close: close, close_before: close_before) if split
      end
      found.reject { |event| filed_again?(event, found) }.sort_by { |event| [-event.date.jd, event.symbol] }
    end

    def filed_again?(event, events)
      events.any? do |other|
        [other.symbol, other.split] == [event.symbol, event.split] && (other.date - event.date).between?(1, REPEAT_DAYS)
      end
    end

    def split_bars(asset_ids)
      Value.where(asset_id: asset_ids, date: session.date.prev_year(YEARS - 1).beginning_of_year..session.date)
           .where.not(stock_splits: [0, 1]).pluck(:asset_id, :date, :stock_splits, :close, CLOSE_BEFORE_SQL)
    end

    def event(stock, date, split, closes)
      comparable = closes.values.all? { |close| close&.positive? } && split.rescaled?(**closes)
      Event.new(symbol: stock.symbol, name: stock.processed_name, date: date, split: split,
                change_percent: (change_percent(closes[:close_before], stock.current_price) if comparable))
    end

    def change_percent(first_price, last_price)
      PriceChange.new(first_price: first_price, last_price: last_price).percent_change
    end
  end
end
