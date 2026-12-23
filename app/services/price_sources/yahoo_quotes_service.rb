# frozen_string_literal: true

module PriceSources
  # The current price of up to 20 symbols in one request, and for +day+ the session's prices every 5 minutes.
  # A symbol without a usable price is left out.
  class YahooQuotesService
    include Callable

    class RateLimitedError < FetchError; end

    SPARK_URL = "https://query2.finance.yahoo.com/v7/finance/spark"
    MAX_SYMBOLS = 20
    TIMEOUT = 5

    def initialize(symbols:, day: false, http: ImpersonatedHttpService.new)
      raise ArgumentError, "#{symbols.size} symbols, at most #{MAX_SYMBOLS}" if symbols.size > MAX_SYMBOLS

      @symbols = symbols
      @day = day
      @http = http
    end

    def call
      params = { symbols: @symbols.join(","), range: "1d", interval: @day ? "5m" : "1d" }
      response = @http.get(SPARK_URL, params: params, timeout: TIMEOUT)
      raise RateLimitedError, "live quotes: too many requests" if response.status == 429
      raise FetchError, "live quotes: Yahoo answered #{response.status}" unless [200, 404].include?(response.status)

      results(response.body).filter_map { |result| quote(result) }
    end

    private

    def results(body)
      case JSON.parse(body, symbolize_names: true)
      in { spark: { result: Array => found } } then found
      in { spark: { error: { code: "Not Found" } } } then [] # a 404, for symbols that are all unknown
      end
    rescue JSON::ParserError, NoMatchingPatternError
      raise FetchError, "live quotes: unreadable answer"
    end

    def quote(result)
      answer = result.dig(:response, 0)
      YahooQuoteAnswer.new(answer, day: @day).quote(result[:symbol]) if answer && @symbols.include?(result[:symbol])
    end
  end
end
