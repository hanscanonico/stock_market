# frozen_string_literal: true

module PriceSources
  # One chart result in, the rows asset_data.py stores from yfinance 1.7.0's history(auto_adjust=True) out,
  # step for step, so both sources store the same bars (ADR 0010). Nothing comes back without bars.
  class YahooChartRowsService
    include Callable

    # Keep in sync with MINOR_UNITS in asset_data.py.
    MINOR_UNITS = { "GBp" => "GBP", "GBX" => "GBP", "ZAc" => "ZAR", "ILA" => "ILS", "USX" => "USD" }.freeze
    MINOR_UNIT_FIELDS = %i[open high low close dividends].freeze
    PRICE_FIELDS = %i[open high low close].freeze
    DATA_FIELDS = (PRICE_FIELDS + %i[volume dividends stock_splits]).freeze
    QUOTE_FIELDS = %w[open high low close volume].freeze
    DAY = 86_400
    UNFINISHED_SESSION = "only an unfinished session"

    def initialize(result, now:, since: nil)
      @result = result
      @meta = result.fetch("meta")
      @now = now
      @since = since
    end

    def call
      bars = sessions
      return [] if bars.empty?

      rows = adjusted(bars).reject { |row| no_data?(row) }
      return [] if rows.empty?

      finished = finished_sessions(rows)
      raise FetchError, "#{symbol}: #{UNFINISHED_SESSION}" if finished.empty?

      finished.map { |row| stored(in_major_units(row)) }
    end

    private

    def symbol
      @meta["symbol"]
    end

    def zone
      @zone ||= ActiveSupport::TimeZone[@meta["exchangeTimezoneName"].to_s] || unreadable("no exchange timezone")
    end

    def unreadable(reason)
      raise FetchError, "#{symbol}: unreadable chart: #{reason}"
    end

    # Yahoo's nesting down a path, nil where it stops; anything else on the way makes the chart unreadable.
    def at(node, *path)
      path.reduce(node) do |current, key|
        break if current.nil?

        container = key.is_a?(Integer) ? Array : Hash
        unreadable("no #{container.name.downcase} at #{path.join('.')}") unless current.is_a?(container)
        current[key]
      end
    end

    # Yahoo would answer yfinance's own window, which opens at midnight on the since date in the exchange's zone.
    def in_window?(stamp)
      @window_start ||= @since&.in_time_zone(zone)&.to_i
      @window_start.nil? || stamp >= @window_start
    end

    def sessions
      bars = quotes
      return [] if bars.empty?

      bars = merge(bars, events("dividends") { |event| float(event["amount"]) }, :dividends)
      bars.each { |bar| bar[:dividends] ||= 0.0 }
      bars = merge(bars, events("splits") { |event| split_ratio(event) }, :stock_splits)
      bars.each { |bar| bar[:stock_splits] ||= 0.0 }
      without_live_duplicate(bars).uniq { |bar| bar[:date] }
    end

    def quotes
      quote = at(@result, "indicators", "quote", 0) || {}
      unreadable("the quote isn't an object") unless quote.is_a?(Hash)
      return [] if quote.empty?

      bars = by_stamp(quote_bars(quote).select { |bar| in_window?(bar[:stamp]) })
      bars.pop if bars.any? && bars.last[:stamp] >= @now.to_i
      bars.each { |bar| bar.merge!(dated(bar[:stamp])) }
    end

    def quote_bars(quote)
      stamps = @result["timestamp"]
      columns = QUOTE_FIELDS.to_h { |field| [field.to_sym, quote[field]] }.merge(adjclose: adjcloses(quote))
      unreadable("quotes don't match the timestamps") unless aligned?(columns, stamps)

      stamps.each_with_index.map do |stamp, index|
        prices = columns.except(:volume).transform_values { |values| float(values[index]) }
        prices.merge(stamp: stamp, volume: columns[:volume][index])
      end
    end

    def adjcloses(quote)
      @result["indicators"].key?("adjclose") ? at(@result, "indicators", "adjclose", 0, "adjclose") : quote["close"]
    end

    def aligned?(columns, stamps)
      stamps.is_a?(Array) && stamps.all?(Numeric) &&
        columns.values.all? { |values| values.is_a?(Array) && values.size == stamps.size }
    end

    # yfinance moves a bar Yahoo stamped at 22:00 or 23:00 to the next midnight, a timezone slip on Yahoo's side.
    def dated(stamp)
      time = zone.at(stamp)
      time += (24 - time.hour).hours if time.min.zero? && [22, 23].include?(time.hour)
      { time: time, date: time.to_date }
    end

    def events(kind)
      recorded = at(@result, "events", kind) || {}
      unreadable("unreadable #{kind}") unless recorded.is_a?(Hash) && recorded.values.all?(Hash)

      list = recorded.values.map { |event| { stamp: event["date"], value: yield(event) } }
      unreadable("an unreadable #{kind} event") unless list.all? { |event| readable_event?(event) }

      by_stamp(list.select { |event| in_window?(event[:stamp]) })
    end

    def readable_event?(event)
      event[:stamp].is_a?(Numeric) && !event[:value].nil?
    end

    def split_ratio(event)
      numerator = float(event["numerator"])
      denominator = float(event["denominator"])
      numerator / denominator if numerator && denominator
    end

    # safe_merge_dfs: an event joins the last bar dated on or before it; past the last bar it gets a bar of its own.
    def merge(bars, events, field)
      events = joinable(bars, events)
      return bars if events.empty?

      bars = with_event_rows(bars, events)
      totals = events.group_by { |event| bar_date_for(bars, event[:date]) }
      bars.each { |bar| bar[field] = combine(field, totals[bar[:date]]) if totals.key?(bar[:date]) }
    end

    # From the first bar's day to the end of the request, as yfinance slices them.
    def joinable(bars, events)
      first_day = bars.first[:time].beginning_of_day
      events.filter_map do |event|
        time = zone.at(event[:stamp])
        event.merge(date: time.to_date) if time >= first_day && event[:stamp] < @now.to_i
      end
    end

    # Past the last bar means a full 24 hours after its midnight, as pandas adds a day across a clock change.
    def with_event_rows(bars, events)
      last_bar_end = bars.last[:date].in_time_zone(zone) + DAY
      beyond = events.select { |event| event[:date].in_time_zone(zone) >= last_bar_end }
      return bars if beyond.empty?

      rows = beyond.map { |event| { date: event[:date], volume: 0 } }
      (bars + rows).each_with_index.sort_by { |bar, index| [bar[:date], index] }.map(&:first)
    end

    def bar_date_for(bars, date)
      after = bars.bsearch_index { |bar| bar[:date] > date } || bars.size
      bars[after - 1][:date]
    end

    def combine(field, events)
      values = events.pluck(:value)
      field == :stock_splits ? values.inject(:*) : values.sum
    end

    # fix_Yahoo_returning_live_separate: a trading day can come twice at the end, and the later row wins.
    def without_live_duplicate(bars)
      return bars unless bars.size > 1 && bars[-1][:date] == bars[-2][:date]

      bars[0...-2] + [bars[-1]]
    end

    def adjusted(bars)
      bars.map do |bar|
        ratio = bar[:adjclose] / bar[:close] if bar[:adjclose] && bar[:close]
        { date: bar[:date], open: scaled(bar[:open], ratio), high: scaled(bar[:high], ratio),
          low: scaled(bar[:low], ratio), close: bar[:adjclose], volume: volume(bar[:volume]),
          dividends: bar[:dividends], stock_splits: bar[:stock_splits] }
      end
    end

    def scaled(price, ratio)
      price * ratio if price && ratio
    end

    def volume(value)
      return 0 if value.nil?

      unreadable("a volume that isn't a number") unless value.is_a?(Numeric)
      value.to_f.finite? ? value.to_i : 0
    end

    def no_data?(row)
      DATA_FIELDS.all? { |field| row[field].nil? || nan?(row[field]) || row[field].zero? }
    end

    def finished_sessions(rows)
      regular = at(@meta, "currentTradingPeriod", "regular") || {}
      unreadable("an unreadable trading period") unless regular.is_a?(Hash)
      return rows unless regular.key?("start") && regular.key?("end")

      unreadable("an unreadable trading period") unless regular.values_at("start", "end").all?(Numeric)
      return rows if @now >= Time.zone.at(regular["end"])

      session_day = zone.at(regular["start"]).to_date
      rows.select { |row| row[:date] < session_day }
    end

    def in_major_units(row)
      currency = @meta["currency"]
      unreadable("a currency that isn't text") unless currency.nil? || currency.is_a?(String)
      return row.merge(currency: currency.presence) unless MINOR_UNITS.key?(currency)

      major = MINOR_UNIT_FIELDS.index_with { |field| row[field] && (row[field] / 100) }
      row.merge(major, currency: MINOR_UNITS[currency])
    end

    # What a value becomes through asset_data.py's CSV and CsvRowsService: no NaN or infinity, a missing
    # dividend or split is zero.
    def stored(row)
      row.merge(PRICE_FIELDS.index_with { |field| finite(row[field]) },
                dividends: row[:dividends].nil? ? 0.0 : finite(row[:dividends]),
                stock_splits: finite(row[:stock_splits]))
    end

    def finite(value)
      value if value&.finite?
    end

    def float(value)
      return if value.nil? || nan?(value)

      value.is_a?(Numeric) ? value.to_f : unreadable("a value that isn't a number: #{value.inspect.truncate(40)}")
    end

    def nan?(value)
      value.is_a?(Float) && value.nan?
    end

    def by_stamp(list)
      list.each_with_index.sort_by { |item, index| [item[:stamp], index] }.map(&:first)
    end
  end
end
