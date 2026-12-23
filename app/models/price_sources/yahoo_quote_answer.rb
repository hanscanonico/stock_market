# frozen_string_literal: true

module PriceSources
  # What the source says of one symbol's current session, turned into our units and times.
  class YahooQuoteAnswer
    def initialize(answer, day: false)
      @answer = answer
      @meta = answer[:meta] || {}
      @day = day
      @now = Time.current
    end

    def quote(symbol)
      zone = ActiveSupport::TimeZone[@meta[:exchangeTimezoneName].to_s]
      return unless zone && prices.values.all? { |price| price&.positive? } && times.values.all?

      LiveQuotes::Quote.new(symbol: symbol, zone: zone.name, fetched_at: @now, points: points, drawn_at: (@now if @day),
                            low: in_units(@meta[:regularMarketDayLow]), high: in_units(@meta[:regularMarketDayHigh]),
                            **prices, **times)
    end

    private

    def prices
      { price: in_units(@meta[:regularMarketPrice]), previous_close: in_units(@meta[:chartPreviousClose]) }
    end

    # A price stamped ahead of our clock would hold off every later one.
    def times
      session = @meta.dig(:currentTradingPeriod, :regular) || {}
      { at: @meta[:regularMarketTime]&.clamp(..@now.to_i),
        opens_at: session[:start], closes_at: closing(session[:end]) }.transform_values { it && Time.zone.at(it) }
    end

    # Coins and currencies trade round the clock, in sessions said to end at 23:59.
    def closing(seconds) = seconds && (seconds % 3600 == 59 * 60 ? seconds + 60 : seconds)

    # The single point of an answer without the day is the current price.
    def points
      return unless @day

      closes = @answer.dig(:indicators, :quote, 0, :close).to_a
      @answer[:timestamp].to_a.zip(closes).filter_map { |at, close| [at, in_units(close)] if close }
    end

    def in_units(price) = price && (price / unit)
    def unit = YahooChartRowsService::MINOR_UNITS.key?(@meta[:currency]) ? 100.0 : 1.0
  end
end
