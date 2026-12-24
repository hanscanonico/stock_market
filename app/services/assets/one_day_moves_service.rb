# frozen_string_literal: true

module Assets
  class OneDayMovesService
    include Callable
    include CachedUntilStockSync

    MIN_PERCENT = 10
    LARGE_PERCENT = 20
    # Shares sold before a listing, and those of bankrupt companies, can double on a few hundred trades.
    MIN_TRADED = 10_000_000
    # The first session of a year needs the close of the one before.
    HOLIDAY_DAYS = 7

    Move = Data.define(:symbol, :name, :date, :change_percent, :change_since)
    Result = Data.define(:session_date, :compared, :falls, :rises, :large_falls, :large_rises)

    # A stock that misses a session is left out until it has two in a row: the gap can hide a split.
    SQL = <<~SQL.squish
      WITH bars AS (
        SELECT asset_id, date, close::float8 AS close, close::float8 * volume AS traded,
               LAG(date) OVER sessions AS date_before,
               LAG(close::float8) OVER sessions AS close_before,
               LAG(close::float8 * volume) OVER sessions AS traded_before
        FROM asset_values
        WHERE asset_id IN (:asset_ids) AND date BETWEEN :from AND :to AND close > 0
        WINDOW sessions AS (PARTITION BY asset_id ORDER BY date)
      ), calendar AS (
        SELECT date, LAG(date) OVER (ORDER BY date) AS date_before
        FROM bars
        GROUP BY date
        HAVING COUNT(*) * 2 > (SELECT COUNT(DISTINCT asset_id) FROM bars)
      )
      SELECT asset_id, date, close, (close / close_before - 1) * 100 AS change
      FROM bars JOIN calendar USING (date, date_before)
      WHERE date >= :first AND LEAST(traded, traded_before) >= :min_traded
        AND ROUND(ABS(close / close_before - 1)::numeric * 100, 1) >= :min_percent
    SQL

    def initialize(dates:, limit: 20, min_percent: MIN_PERCENT)
      @dates = dates
      @limit = limit
      @min_percent = min_percent
    end

    def call
      cache_until_stock_sync("one_day_moves", @dates.begin, @dates.end, @limit, @min_percent) { result if session.date }
    end

    private

    def result
      falls, rises = rows.partition { |row| row.fetch("change").negative? }
      Result.new(session_date: session.date, compared: compared,
                 falls: moves(falls.sort_by { |row| [row.fetch("change"), row.fetch("date")] }),
                 rises: moves(rises.sort_by { |row| [-row.fetch("change"), row.fetch("date")] }),
                 large_falls: large(falls), large_rises: large(rises))
    end

    def rows
      @rows ||= Value.connection.select_all(
        Value.sanitize_sql([SQL, { asset_ids: stocks.keys, from: @dates.begin - HOLIDAY_DAYS, first: @dates.begin,
                                   to: @dates.end, min_traded: MIN_TRADED, min_percent: @min_percent }])
      ).to_a
    end

    def compared = Value.where(asset_id: stocks.keys, date: @dates).distinct.count(:asset_id)
    def large(rows) = rows.count { |row| row.fetch("change").abs.round(1) >= LARGE_PERCENT }
    def moves(rows) = rows.first(@limit).map { |row| move(row) }

    def move(row)
      stock = stocks.fetch(row.fetch("asset_id"))
      Move.new(symbol: stock.symbol, name: stock.processed_name, date: row.fetch("date"),
               change_percent: row.fetch("change").round(1), change_since: change_since(row))
    end

    def change_since(row)
      newest = newest_closes[row.fetch("asset_id")]
      return if newest.nil? || row.fetch("date") == session.date

      PriceChange.new(first_price: row.fetch("close"), last_price: newest).percent_change.round(1)
    end

    def newest_closes
      @newest_closes ||= Value.where(asset_id: stocks.keys, date: session.date).pluck(:asset_id, :close).to_h
    end

    def stocks = @stocks ||= session.us_stocks.index_by(&:id)
    def session = @session ||= UsSession.new
  end
end
