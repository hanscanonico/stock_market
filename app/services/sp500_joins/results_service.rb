# frozen_string_literal: true

module Sp500Joins
  # What each company the S&P 500 chose since 2008 did from the last close before it joined, beside an S&P 500 fund
  # over the same sessions, and what the members already in did over those sessions (ADR 0065).
  class ResultsService
    include Callable
    include CachedUntilStockSync

    # Its stored closes take in dividends, as those of the stocks do.
    INDEX = "SPY"
    BEFORE = 12
    # Months after the last close before the change.
    PERIODS = [1, 6, 12, 36, 60].freeze
    CHART = (-12..36)
    # A year before the first change, and a little more for the session on or before it.
    FIRST_DAY = Sp500::KNOWN_FROM << 14

    # Growths are what 1 became, for the stock and for the index over the same sessions.
    Move = Data.define(:from, :to, :stock, :index) do
      def ahead? = stock > index
      def lead = stock - index
    end

    # +missing+: why a chosen company has no close before it joined. +after+ is { months => Move } for each period
    # over by the newest session, +so_far+ the move to it, +chart+ { months => its growth over the index's }.
    Addition = Data.define(:change, :start, :missing, :before, :news, :after, :so_far, :chart) do
      def symbol = change.joined
    end

    # The members at a window's first close priced at both ends: how many, the shares that rose and that beat the
    # index, and the middle growth.
    Earlier = Data.define(:count, :rose, :ahead, :middle)

    # +earlier+ is { [first session, last session] => Earlier }, +alike+ { [symbol, start] => Earlier } of the members
    # that had risen about as much as that new member in the year before it joined (AlikeService).
    Result = Data.define(:additions, :earlier, :newest, :alike)

    # Each member's spell, and its closes on the days asked for.
    SPANS_AND_BARS = <<~SQL.squish
      spans AS (
        SELECT * FROM unnest(ARRAY[:span_assets]::bigint[], ARRAY[:joined]::date[], ARRAY[:left]::date[])
                        AS s (asset_id, joined_on, left_on)),
      bars AS MATERIALIZED (
        SELECT asset_id, date, close::float8 AS close FROM asset_values
        WHERE asset_id = ANY(ARRAY[:span_assets]::bigint[]) AND date = ANY(ARRAY[:days]::date[]))
    SQL

    EARLIER = <<~SQL.squish
      WITH windows AS (
             SELECT * FROM unnest(ARRAY[:ids]::int[], ARRAY[:firsts]::date[], ARRAY[:lasts]::date[],
                                  ARRAY[:index_growths]::float8[]) AS w (id, first_day, last_day, index_growth)),
           #{SPANS_AND_BARS},
           growths AS (
             SELECT windows.id, windows.index_growth, last_bar.close / first_bar.close AS growth
             FROM windows
             JOIN spans ON spans.joined_on <= windows.first_day AND spans.left_on > windows.first_day
             JOIN bars first_bar ON first_bar.asset_id = spans.asset_id AND first_bar.date = windows.first_day
             JOIN bars last_bar ON last_bar.asset_id = spans.asset_id AND last_bar.date = windows.last_day)
      SELECT id, count(*), count(*) FILTER (WHERE growth > 1), count(*) FILTER (WHERE growth > index_growth),
             percentile_cont(0.5) WITHIN GROUP (ORDER BY growth)
      FROM growths GROUP BY id
    SQL

    CLOSES = <<~SQL.squish
      SELECT asset_values.asset_id, asset_values.date, asset_values.close::float8
      FROM asset_values JOIN unnest(ARRAY[:assets]::bigint[], ARRAY[:days]::date[]) AS wanted (asset_id, day)
        ON asset_values.asset_id = wanted.asset_id AND asset_values.date = wanted.day
    SQL

    def call
      last = Assets::Value.where(asset_id: index_id).maximum(:date)
      return unless last

      cache_until_stock_sync("sp500_joins", Sp500::DIGEST, last) do
        additions = Sp500.additions(newest).map { addition(it) }
        Result.new(additions: additions, earlier: earlier(additions), newest: newest,
                   alike: AlikeService.call(additions, span_binds))
      end
    end

    private

    def addition(change)
      start = session_before(change.date)
      return missing(change, start) unless start && close(change.joined, start)

      days = days_of(start)
      Addition.new(change: change, start: start, missing: nil, before: move(change.joined, days[:before], start),
                   news: news(change), after: after(change.joined, start, days),
                   so_far: move(change.joined, start, newest), chart: chart(change.joined, start, days))
    end

    def missing(change, start)
      reason = asset_ids.key?(change.joined) ? "no_close" : Sp500.left_after(change.joined, change.date)&.why
      Addition.new(change: change, start: start, missing: reason || "unpriced", before: nil, news: nil, after: {},
                   so_far: nil, chart: {})
    end

    # S&P announces after the close: the news meets the market at the next session.
    def news(change)
      move(change.joined, *announced_days(change)) if change.announced
    end

    def after(symbol, start, days)
      PERIODS.filter_map { |months| [months, move(symbol, start, days[months])] if passed?(start, months) }.to_h.compact
    end

    def chart(symbol, start, days)
      CHART.filter_map do |months|
        next unless passed?(start, months)

        found = move(symbol, *[days[[:chart, months]], start].minmax)
        [months, months.negative? ? found.index / found.stock : found.stock / found.index] if found
      end.to_h
    end

    # The session each period, and each point of the chart, ends on.
    def days_of(start)
      @days_of ||= {}
      @days_of[start] ||= {
        before: back(start, BEFORE), **PERIODS.index_with { session_on_or_before(start >> it) },
        **CHART.to_h { [[:chart, it], session_on_or_before(start >> it)] }
      }
    end

    def move(symbol, from, to)
      stock = [from, to].map { close(symbol, it) if it }
      return unless stock.all?

      Move.new(from: from, to: to, stock: stock.last / stock.first,
               index: index_close(to) / index_close(from))
    end

    # A period counts once its last day has come.
    def passed?(start, months) = start >> months <= newest

    def back(day, months) = session_on_or_before(day << months)

    def earlier(additions)
      windows = additions.flat_map { |found| [found.before, *found.after.values].compact.map { [it.from, it.to] } }.uniq
      return {} if windows.empty?

      Assets::Value.connection.select_rows(earlier_sql(windows)).to_h do |id, count, rose, ahead, middle|
        count = count.to_i
        [windows[id.to_i],
         Earlier.new(count: count, rose: rose.to_f / count, ahead: ahead.to_f / count, middle: middle.to_f)]
      end
    end

    def earlier_sql(windows)
      sanitize(EARLIER, ids: (0...windows.size).to_a, firsts: windows.map(&:first), lasts: windows.map(&:last),
                        index_growths: windows.map { |from, to| index_close(to) / index_close(from) },
                        days: windows.flatten.uniq, **span_binds)
    end

    def span_binds
      priced = spans.select { asset_ids[it.symbol] }
      left = priced.map { it.to || "infinity" }
      { span_assets: priced.map { asset_ids[it.symbol] }, joined: priced.map(&:from), left: left }
    end

    def sanitize(sql, **binds) = ActiveRecord::Base.sanitize_sql_array([sql, binds])

    def close(symbol, day) = closes.dig(asset_ids[symbol], day)

    def closes
      @closes ||= begin
        wanted = wanted_closes
        rows = Assets::Value.connection.select_rows(sanitize(CLOSES, assets: wanted.map(&:first),
                                                                     days: wanted.map(&:last)))
        rows.each_with_object(Hash.new { |by, id| by[id] = {} }) do |(id, day, value), by|
          by[id.to_i][day.is_a?(Date) ? day : Date.iso8601(day)] = value.to_f
        end
      end
    end

    # [asset id, day] of every close a chosen company's figures read.
    def wanted_closes
      Sp500.additions(newest).select { asset_ids[it.joined] }.flat_map do |change|
        start = session_before(change.date)
        days = start ? [start, newest, *days_of(start).values, *announced_days(change)].compact : []
        days.map { [asset_ids[change.joined], it] }
      end.uniq
    end

    def announced_days(change)
      change.announced ? [session_on_or_before(change.announced), session_after(change.announced)] : []
    end

    def asset_ids
      @asset_ids ||= Asset.where(symbol: [INDEX, *spans.map(&:symbol)].uniq).pluck(:symbol, :id).to_h
    end

    def spans = @spans ||= Sp500.spans
    def index_id = Asset.where(symbol: INDEX).select(:id)
    def newest = sessions.last

    def index_close(day) = index_by_day.fetch(day)
    def index_by_day = @index_by_day ||= index_bars.to_h
    def sessions = @sessions ||= index_bars.map(&:first)

    def session_before(day)
      place = (sessions.bsearch_index { it >= day } || sessions.size) - 1
      sessions[place] unless place.negative?
    end

    def session_on_or_before(day) = session_before(day + 1)
    def session_after(day) = sessions.bsearch { it > day }

    def index_bars
      @index_bars ||= Assets::Value.where(asset_id: index_id, date: FIRST_DAY..)
                                   .order(:date).pluck(:date, Arel.sql("close::float8 AS close_value"))
    end
  end
end
