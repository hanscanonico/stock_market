# frozen_string_literal: true

module PriceSources
  # One symbol's prices every 15 minutes over its last five days of trading.
  class YahooWeekPricesService
    include Callable
    include LiveRequest

    WEEK = { range: "5d", interval: "15m" }.freeze

    def initialize(symbol:, http: ImpersonatedHttpService.new)
      @symbol = symbol
      @http = http
    end

    def call
      answer = live_answer(YahooQuotesService::SPARK_URL, { symbols: @symbol, **WEEK })
      YahooQuoteAnswer.new(prices(answer)).week(@symbol)
    end

    private

    def prices(answer)
      case answer
      in { spark: { result: [{ response: [Hash => found] }] } } then found
      else {}
      end
    end
  end
end
