# frozen_string_literal: true

module PriceSources
  # What the source says of one symbol's current session, turned into our units and times.
  class YahooQuoteAnswer
    NEW_YORK = ActiveSupport::TimeZone["America/New_York"]

    def initialize(answer, day: false)
      @answer = answer
      @meta = answer[:meta] || {}
      @day = day
      @now = Time.current
    end

    def quote(symbol)
      zone = ActiveSupport::TimeZone[@meta[:exchangeTimezoneName].to_s]
      return unless zone && prices.values.all? { |price| price&.positive? } && times.values.all?

      LiveQuotes::Quote.new(symbol: symbol, zone: zone.name, fetched_at: @now, points: points, extended: extended,
                            drawn_at: (@now if @day), low: in_units(@meta[:regularMarketDayLow]),
                            high: in_units(@meta[:regularMarketDayHigh]), **prices, **times)
    end

    def week(symbol) = LiveQuotes::Week.new(symbol: symbol, points: trades, fetched_at: @now)

    private

    def prices
      { price: in_units(@meta[:regularMarketPrice]), previous_close: in_units(previous_close) }
    end

    # For many indexes the chart's previous close is two sessions old. A coin's day change covers 24 hours instead.
    def previous_close
      return @meta[:chartPreviousClose] if coin? || !session_change?

      @meta[:fulldayPrice] - @meta[:fulldayChange]
    end

    # Outside the session these fields follow a share's extended hours, at times at the very price of the close.
    def session_change?
      @meta[:fulldayChange].present? && @meta[:fulldayPrice] == @meta[:regularMarketPrice] &&
        @meta[:fulldayChangePercent] == @meta[:regularMarketChangePercent]
    end

    # A price stamped ahead of our clock would hold off every later one.
    def times
      opening, ending = (@meta.dig(:currentTradingPeriod, :regular) || {}).values_at(:start, :end)
      ending = closing(opening, ending) if opening && ending
      { at: @meta[:regularMarketTime]&.clamp(..@now.to_i),
        opens_at: opening, closes_at: ending }.transform_values { it && Time.zone.at(it) }
    end

    # Coins, currencies and futures have sessions said to end at 23:59.
    def closing(opening, ending)
      ending += 60 if ending % 3600 == 59 * 60
      coin? ? ending : [ending, week_end(opening)].min
    end

    # On Fridays futures stop by 5 p.m. in New York, and the source's last currency prices come before 5:30.
    def week_end(opening) = (NEW_YORK.at(opening).beginning_of_week(:saturday) + 1.week - 6.5.hours).to_i

    # The only ones the source gives in UTC.
    def coin? = @meta[:exchangeTimezoneName] == "UTC"

    # The single point of an answer without the day is the current price.
    def points = (trades.reject { |at, _| extended_session(at) } if @day)

    def trades
      closes = @answer.dig(:indicators, :quote, 0, :close).to_a
      @trades ||= @answer[:timestamp].to_a.zip(closes).filter_map { |at, close| [at, in_units(close)] if close }
    end

    def extended
      return unless @day && extended_periods.any?

      opening, closing = @meta[:currentTradingPeriod].values_at(:pre, :post)
      hours = LiveQuotes::ExtendedHours.new(opens_at: Time.zone.at(opening[:start]),
                                            closes_at: Time.zone.at(closing[:end]))
      return hours.with(at: @now, price: morning_price, session: :before) if morning_price

      at, price = trades.last
      session = at && extended_session(at)
      session ? hours.with(at: Time.zone.at(at), price: price, session: session) : hours
    end

    # Before the opening the current price comes without its trades or their time. Its change stays at zero until the
    # morning's first trade, even beside a price of the evening.
    def morning_price
      morning = @meta[:currentTradingPeriod][:pre]
      return unless (morning[:start]...morning[:end]).cover?(@now.to_i)

      traded = !@meta[:fulldayChangePercent].to_f.zero? && @meta[:fulldayPrice] != @meta[:regularMarketPrice]
      in_units(@meta[:fulldayPrice]) if traded
    end

    def extended_session(at)
      extended_periods.find { |_, periods| periods.any? { |period| (period[:start]...period[:end]).cover?(at) } }&.first
    end

    # Only for symbols that trade outside the session; the periods of others come as a plain list.
    def extended_periods
      periods = @meta[:tradingPeriods]
      return {} unless periods.is_a?(Hash)

      @extended_periods ||= { before: periods[:pre].to_a.flatten, after: periods[:post].to_a.flatten }
    end

    def in_units(price) = price && (price / unit)
    def unit = YahooChartRowsService::MINOR_UNITS.key?(@meta[:currency]) ? 100.0 : 1.0
  end
end
