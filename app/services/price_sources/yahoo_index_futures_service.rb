# frozen_string_literal: true

module PriceSources
  # { index => the hours and last price of its futures, with their price as the index closed }
  # The source's own change starts from the last settlement, and at times still counts the session that has just ended.
  class YahooIndexFuturesService
    include Callable
    include LiveRequest

    FUTURES = { "^GSPC" => "ES=F", "^NDX" => "NQ=F", "^DJI" => "YM=F", "^RUT" => "RTY=F" }.freeze
    # Its sessions are those of the other three.
    CLOCK = "^GSPC"
    STEP = 15.minutes
    # Of whole days and of short ones. A point stamped so is the close, and any other covers the STEP after it.
    CLOSES = %w[16:00 13:00].freeze

    def initialize(http: ImpersonatedHttpService.new)
      @http = http
    end

    def call
      answers = answers_by_symbol
      closed_at = last_close(answers[CLOCK])
      return {} unless closed_at

      FUTURES.filter_map do |index, symbol|
        hours = answers[symbol] && hours(symbol, answers[symbol], closed_at)
        [index, hours] if hours
      end.to_h
    end

    private

    def answers_by_symbol
      params = { symbols: [CLOCK, *FUTURES.values].join(","), **YahooWeekPricesService::WEEK }
      live_answer(YahooQuotesService::SPARK_URL, params) => { spark: { result: Array => results } }
      results.to_h { |result| [result[:symbol], result.dig(:response, 0)] }
    rescue NoMatchingPatternError
      unreadable
    end

    # Nil in a session, and after it until the source has its last prices.
    def last_close(answer)
      session = answer&.dig(:meta, :currentTradingPeriod, :regular)
      at = session && closing_time(prices(answer).last&.first)
      now = Time.current.to_i
      at if at && (now < session[:start] || (now >= session[:end] && at >= session[:end]))
    end

    def closing_time(last)
      return unless last

      CLOSES.include?(YahooQuoteAnswer::NEW_YORK.at(last).strftime("%H:%M")) ? last : last + STEP.to_i
    end

    def prices(answer) = YahooQuoteAnswer.new(answer).week(nil).points

    def hours(symbol, answer, closed_at)
      quote = YahooQuoteAnswer.new(answer).quote(symbol)
      _, base = prices(answer).rfind { |at, _| at < closed_at }
      return unless quote && base

      known = quote.to_h.slice(:opens_at, :closes_at, :price, :at)
      LiveQuotes::ExtendedHours.new(**known, session: :futures, base: base)
    end
  end
end
