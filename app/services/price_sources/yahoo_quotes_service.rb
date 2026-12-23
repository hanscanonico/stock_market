# frozen_string_literal: true

module PriceSources
  # The current price of up to 20 symbols in one request. A symbol without a usable price is left out.
  class YahooQuotesService
    include Callable

    class RateLimitedError < FetchError; end

    SPARK_URL = "https://query2.finance.yahoo.com/v7/finance/spark"
    MAX_SYMBOLS = 20
    TIMEOUT = 5

    def initialize(symbols:, http: ImpersonatedHttpService.new)
      raise ArgumentError, "#{symbols.size} symbols, at most #{MAX_SYMBOLS}" if symbols.size > MAX_SYMBOLS

      @symbols = symbols
      @http = http
    end

    def call
      params = { symbols: @symbols.join(","), range: "1d", interval: "1d" }
      response = @http.get(SPARK_URL, params: params, timeout: TIMEOUT)
      raise RateLimitedError, "live quotes: too many requests" if response.status == 429
      raise FetchError, "live quotes: Yahoo answered #{response.status}" unless [200, 404].include?(response.status)

      @now = Time.current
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
      meta = result.dig(:response, 0, :meta)
      return unless meta && @symbols.include?(result[:symbol])

      prices = prices(meta)
      times = times(meta)
      zone = ActiveSupport::TimeZone[meta[:exchangeTimezoneName].to_s]
      return unless zone && prices.values.all? { |price| price&.positive? } && times.values.all?

      LiveQuotes::Quote.new(symbol: result[:symbol], zone: zone.name, fetched_at: @now, **prices, **times)
    end

    def prices(meta)
      unit = YahooChartRowsService::MINOR_UNITS.key?(meta[:currency]) ? 100.0 : 1.0
      { price: meta[:regularMarketPrice], previous_close: meta[:chartPreviousClose] }
        .transform_values { it && (it / unit) }
    end

    # A price stamped ahead of our clock would hold off every later one.
    def times(meta)
      session = meta.dig(:currentTradingPeriod, :regular) || {}
      { at: meta[:regularMarketTime]&.clamp(..@now.to_i), opens_at: session[:start], closes_at: closing(session[:end]) }
        .transform_values { it && Time.zone.at(it) }
    end

    # Coins and currencies trade round the clock, in sessions said to end at 23:59.
    def closing(seconds) = seconds && (seconds % 3600 == 59 * 60 ? seconds + 60 : seconds)
  end
end
