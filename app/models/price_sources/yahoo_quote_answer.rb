# frozen_string_literal: true

module PriceSources
  # What the source says of one symbol's current session, turned into our units and times.
  class YahooQuoteAnswer
    NEW_YORK = ActiveSupport::TimeZone["America/New_York"]
    # [month, day] of the sessions that end early each year, and when. The source gives them their usual end, but knows
    # those of London, New York and Hong Kong.
    EVES = [[12, 24], [12, 31]].freeze
    EARLY_CLOSES = {
      "Europe/Paris" => [EVES, 14.hours + 5.minutes], "Europe/Amsterdam" => [EVES, 14.hours + 5.minutes],
      "Europe/Brussels" => [EVES, 14.hours + 5.minutes], "Europe/Madrid" => [EVES, 14.hours],
      "Europe/Berlin" => [[[12, 30]], 14.hours], "America/Toronto" => [[[12, 24]], 13.hours]
    }.freeze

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
                            high: in_units(@meta[:regularMarketDayHigh]), volume: @meta[:regularMarketVolume],
                            **prices, **times)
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
      opening, ending = session_bounds
      ending = closing(opening, ending) if opening && ending
      { at: @meta[:regularMarketTime]&.clamp(..@now.to_i),
        opens_at: opening, closes_at: ending }.transform_values { it && Time.zone.at(it) }
    end

    # On New York's short days the source gives futures the session of shares, between the hours they do trade.
    def session_bounds
      before, session, after = @meta[:currentTradingPeriod]&.values_at(:pre, :regular, :post)
      return [before[:start], after[:end]] if before && after && @meta[:instrumentType] == "FUTURE"

      session&.values_at(:start, :end)
    end

    # Coins, currencies and futures have sessions said to end at 23:59.
    def closing(opening, ending)
      ending += 60 if ending % 3600 == 59 * 60
      coin? ? ending : [ending, week_end(opening), early_close(opening)].compact.min
    end

    def early_close(opening)
      days, time = EARLY_CLOSES[@meta[:exchangeTimezoneName]]
      return unless days

      midnight = ActiveSupport::TimeZone[@meta[:exchangeTimezoneName]].at(opening).midnight
      (midnight + time).to_i if days.include?([midnight.month, midnight.day])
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

    # US stocks and funds alone.
    def extended
      return unless @meta[:hasPrePostMarketData] && today.values.all?

      LiveQuotes::ExtendedHours.new(opens_at: Time.zone.at(today[:before][:start]),
                                    closes_at: Time.zone.at(today[:after][:end]), **last_extended_trade)
    end

    # A trade of the day's points has a time, and the current price has none.
    def last_extended_trade
      at, price = trades.last if @day
      session = at && extended_session(at)
      if trading_in && trading_in != session
        { at: @now, price: in_units(@meta[:fulldayPrice]), session: trading_in }
      else
        session ? { at: Time.zone.at(at), price: price, session: session } : {}
      end
    end

    # Outside the session, the change of the current price stays at zero until a first trade, even beside an odd price.
    def trading_in
      return if @meta[:fulldayChangePercent].to_f.zero? || @meta[:fulldayPrice] == @meta[:regularMarketPrice]

      today.find { |_, period| during?(period, @now.to_i) }&.first
    end

    def today = { before: @meta.dig(:currentTradingPeriod, :pre), after: @meta.dig(:currentTradingPeriod, :post) }
    def during?(period, at) = (period[:start]...period[:end]).cover?(at)

    def extended_session(at)
      extended_periods.find { |_, periods| periods.any? { |period| during?(period, at) } }&.first
    end

    # Those of the day's points. Symbols that only trade in the session have a plain list.
    def extended_periods
      periods = @meta[:tradingPeriods]
      return {} unless periods.is_a?(Hash)

      @extended_periods ||= { before: periods[:pre].to_a.flatten, after: periods[:post].to_a.flatten }
    end

    def in_units(price) = price && (price / unit)
    def unit = YahooChartRowsService::MINOR_UNITS.key?(@meta[:currency]) ? 100.0 : 1.0
  end
end
