# frozen_string_literal: true

module PriceSources
  # The current price of up to 20 symbols in one request, and for +day+ the session's prices every 5 minutes.
  # A symbol without a usable price is left out.
  class YahooQuotesService
    include Callable
    include LiveRequest

    SPARK_URL = "https://query2.finance.yahoo.com/v7/finance/spark"
    MAX_SYMBOLS = 20
    PRICES = { interval: "1d" }.freeze
    DAY = { interval: "5m", includePrePost: true }.freeze

    def initialize(symbols:, day: false, http: ImpersonatedHttpService.new)
      raise ArgumentError, "#{symbols.size} symbols, at most #{MAX_SYMBOLS}" if symbols.size > MAX_SYMBOLS

      @symbols = symbols
      @day = day
      @http = http
    end

    def call
      params = { symbols: @symbols.join(","), range: "1d", **(@day ? DAY : PRICES) }
      results(live_answer(SPARK_URL, params)).filter_map { |result| quote(result) }
    end

    private

    def results(answer)
      case answer
      in { spark: { result: Array => found } } then found
      in { spark: { error: { code: "Not Found" } } } then []
      end
    rescue NoMatchingPatternError
      unreadable
    end

    def quote(result)
      answer = result.dig(:response, 0)
      YahooQuoteAnswer.new(answer, day: @day).quote(result[:symbol]) if answer && @symbols.include?(result[:symbol])
    end
  end
end
