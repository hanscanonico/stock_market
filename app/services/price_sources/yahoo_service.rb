# frozen_string_literal: true

module PriceSources
  # Yahoo's chart endpoint, read directly: one request per asset, errors classified by HTTP status (ADR 0010).
  class YahooService
    CHART_URL = "https://query2.finance.yahoo.com/v8/finance/chart/"
    NO_DATA_REASON = "No data found"
    MAX_HISTORY = 3_122_064_000 # yfinance's period="max", in seconds
    CONTROL_SYMBOL = "^GSPC"
    CONTROL_PARAMS = { range: "5d", interval: "1d", includePrePost: false, events: "div,splits" }.freeze
    # What curl_cffi escaped for yfinance in a symbol: ^GSPC goes out as %5EGSPC, EURUSD=X as is.
    PATH_UNSAFE = /[^\w.\-~=]/

    def self.chart_url(symbol)
      CHART_URL + symbol.gsub(PATH_UNSAFE) { |char| char.bytes.map { |byte| format("%%%02X", byte) }.join }
    end

    # A since date opens the window a day early, before midnight in any exchange's zone; the rows trim it.
    def self.chart_params(since:, now:)
      start = since ? (since - 1).to_time(:utc) : now - MAX_HISTORY
      { period1: start.to_i, period2: now.to_i, interval: "1d", includePrePost: false, events: "div,splits" }
    end

    def initialize(http: ImpersonatedHttpService.new)
      @http = http
    end

    def name_for(_symbol)
      "yahoo"
    end

    def fetch(symbol:, since:)
      now = Time.current
      rows = rows_for(symbol, self.class.chart_params(since: since, now: now), now: now, since: since)
      return rows if rows.any?

      window = since ? "since #{since.iso8601}" : "in its whole history"
      missing = "#{symbol}: no finished bars #{window}"
      control_failure = control_failure(now)
      raise NoDataError, "#{missing}, while #{CONTROL_SYMBOL} has some" unless control_failure

      raise FetchError, "#{missing}, and #{control_failure}"
    end

    private

    def rows_for(symbol, params, now:, since:)
      response = @http.get(self.class.chart_url(symbol), params: params)
      YahooChartRowsService.call(chart_result(symbol, response), now: now, since: since)
    end

    def chart_result(symbol, response)
      raise no_data_or_failure(symbol, response) unless response.status == 200

      results = dig_object(parse(symbol, response.body), "chart", "result")
      result = results.first if results.is_a?(Array)
      raise FetchError, "#{symbol}: unreadable answer: no chart" unless result.is_a?(Hash) && result["meta"].is_a?(Hash)

      result
    end

    def no_data_or_failure(symbol, response)
      reason = yahoo_reason(response) if response.status == 404
      return NoDataError.new("#{symbol}: #{reason}") if reason.is_a?(String) && reason.start_with?(NO_DATA_REASON)

      FetchError.new("#{symbol}: Yahoo answered #{response.status}")
    end

    def yahoo_reason(response)
      dig_object(JSON.parse(response.body), "chart", "error", "description")
    rescue JSON::ParserError
      nil
    end

    def dig_object(node, *keys)
      keys.reduce(node) { |current, key| current.is_a?(Hash) ? current[key] : break }
    end

    def parse(symbol, body)
      parsed = JSON.parse(body, allow_nan: true)
      parsed.is_a?(Hash) ? parsed : raise(FetchError, "#{symbol}: unreadable answer: not a chart")
    rescue JSON::ParserError => e
      raise FetchError, "#{symbol}: unreadable answer: #{e.message.truncate(200)}"
    end

    # Nil when ^GSPC has bars: Yahoo is answering, so the empty window is the symbol's own.
    def control_failure(now)
      return if rows_for(CONTROL_SYMBOL, CONTROL_PARAMS, now: now, since: nil).any?

      "#{CONTROL_SYMBOL} has none either"
    rescue FetchError, NoDataError => e
      "#{CONTROL_SYMBOL} failed too: #{e.message}"
    end
  end
end
