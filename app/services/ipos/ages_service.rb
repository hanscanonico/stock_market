# frozen_string_literal: true

module Ipos
  # What a buyer at the first close of each stock of IpoList had at each later session, dividends included, next to
  # the same days in an S&P 500 fund.
  class AgesService
    include Callable
    include CachedUntilStockSync

    # Its stored closes take in dividends, as those of the stocks do.
    INDEX = "SPY"
    # Five years of sessions: the longest period counted.
    LONGEST = 1_260
    # Sessions where the index is kept: a month, six months, a year, three years and five.
    POINTS = [21, 126, 252, 756, LONGEST].freeze

    # One row a stock: its growth up to LONGEST sessions, the days of POINTS, and the bars QuotedClose needs (the first,
    # the dividends and splits, and the session before each dividend), oldest first.
    STOCKS = <<~SQL.squish
      WITH bars AS (
        SELECT v.asset_id, v.date, v.close::float8 AS close, coalesce(v.dividends, 0)::float8 AS paid,
               coalesce(v.stock_splits, 0)::float8 AS split, row_number() OVER bars - 1 AS session,
               first_value(v.close::float8) OVER bars AS first_close, lead(coalesce(v.dividends, 0)) OVER bars AS next_paid
        FROM asset_values v JOIN (VALUES %s) AS listed (asset_id, first_day) ON listed.asset_id = v.asset_id
        WHERE v.date >= listed.first_day
        WINDOW bars AS (PARTITION BY v.asset_id ORDER BY v.date)
      )
      SELECT asset_id, min(date) AS first_day, count(*) - 1 AS age, max(date) AS last_date,
             (array_agg(close / first_close ORDER BY date DESC))[1] AS last_growth,
             min(close / first_close) FILTER (WHERE session > 0) AS lowest,
             string_agg((close / first_close)::float4::text, ',' ORDER BY date) FILTER (WHERE session <= #{LONGEST}) AS growth,
             string_agg(date::text, ',' ORDER BY date) FILTER (WHERE session IN (#{POINTS.join(', ')})) AS point_days,
             string_agg(concat_ws(' ', date, close, paid, split), ',' ORDER BY date)
               FILTER (WHERE session = 0 OR paid > 0 OR split > 0 OR next_paid > 0) AS events
      FROM bars GROUP BY asset_id
    SQL

    # +growth+: what 1 became at each session from the first close, up to LONGEST, packed as 4-byte floats to keep the
    # cached value small. +index_points+: the same for the index at each of POINTS the stock reached.
    Listing = Data.define(:entry, :first_close, :growth, :index_points, :age, :last_date, :last_growth,
                          :last_index_growth, :lowest) do
      delegate :symbol, :first_day, :offer, :direct?, :listed_as, :returned, :young?, to: :entry

      def at(sessions)
        growth.unpack1("e", offset: sessions * 4) if sessions * 4 < growth.bytesize
      end

      def index_at(sessions) = index_points[sessions]
      def line = growth.unpack("e*")
    end

    Stock = Data.define(:first_day, :age, :last_date, :last_growth, :lowest, :growth, :point_days, :events)

    def call
      cache_until_stock_sync("ipo_ages", IpoList::DIGEST) do
        stocks = stocks_by_asset
        IpoList::ENTRIES.values.filter_map { |entry| listing(entry, stocks[asset_ids[entry.symbol]]) }
      end
    end

    private

    def listing(entry, stock)
      return unless stock&.first_day == entry.first_day && (start = index_close_on(entry.first_day))

      points = POINTS.zip(stock.point_days).select(&:last).to_h { |at, day| [at, index_close_on(day) / start] }
      Listing.new(entry: entry, first_close: QuotedClose.on(stock.events.reverse, entry.first_day).round(2),
                  growth: stock.growth.pack("e*"), index_points: points,
                  age: stock.age, last_date: stock.last_date, last_growth: stock.last_growth,
                  last_index_growth: index_close_on(stock.last_date) / start, lowest: stock.lowest)
    end

    # { asset_id => Stock }
    def stocks_by_asset
      listed = IpoList::ENTRIES.values.filter_map do |entry|
        [asset_ids[entry.symbol], entry.first_day] if asset_ids[entry.symbol]
      end
      return {} if listed.empty?

      values = listed.map do |id, day|
        ActiveRecord::Base.sanitize_sql_array(["(?::bigint, ?::date)", id, day])
      end.join(", ")
      Assets::Value.connection.select_rows(format(STOCKS, values)).to_h { |id, *row| [id.to_i, stock(*row)] }
    end

    def stock(first_day, age, last_date, last_growth, lowest, growth, point_days, events)
      Stock.new(first_day: day(first_day), age: age.to_i, last_date: day(last_date), last_growth: last_growth.to_f,
                lowest: lowest&.to_f, growth: growth.split(",").map(&:to_f),
                point_days: point_days.to_s.split(",").map { day(it) }, events: events.split(",").map { event(it) })
    end

    def event(bar)
      date, *numbers = bar.split
      [day(date), *numbers.map(&:to_f)]
    end

    def day(value) = Date.iso8601(value.to_s)

    # nil before the index has a close.
    def index_close_on(day)
      place = (index_bars.bsearch_index { it.first > day } || index_bars.size) - 1
      index_bars[place].second unless place.negative?
    end

    def index_bars
      from = IpoList::ENTRIES.values.map(&:first_day).min - 7
      @index_bars ||= Assets::Value.where(asset_id: asset_ids[INDEX], date: from..).order(:date)
                                   .pluck(:date, Arel.sql("close::float8 AS close_value"))
    end

    def asset_ids
      @asset_ids ||= Asset.where(symbol: [*IpoList::ENTRIES.keys, INDEX]).pluck(:symbol, :id).to_h
    end
  end
end
