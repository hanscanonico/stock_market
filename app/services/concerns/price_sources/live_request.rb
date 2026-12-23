# frozen_string_literal: true

module PriceSources
  # One request for current prices: it gives up quickly, and tells a refusal from any other failure. A 404 can be an
  # answer, for symbols that are all unknown.
  module LiveRequest
    class RateLimitedError < FetchError; end

    TIMEOUT = 5

    private

    def live_answer(url, params)
      response = @http.get(url, params: params, timeout: TIMEOUT)
      raise RateLimitedError, "live quotes: too many requests" if response.status == 429
      raise FetchError, "live quotes: Yahoo answered #{response.status}" unless [200, 404].include?(response.status)

      JSON.parse(response.body, symbolize_names: true)
    rescue JSON::ParserError
      unreadable
    end

    def unreadable = raise(FetchError, "live quotes: unreadable answer")
  end
end
