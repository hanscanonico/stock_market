# frozen_string_literal: true

module PriceSources
  # A symbol it has no answer for fails the spec rather than reaching Yahoo.
  class FakeYahooHttp
    attr_reader :requests

    def initialize
      @answers = {}
      @requests = []
    end

    def answer(symbol, status:, body:)
      @answers[symbol] = ImpersonatedHttpService::Response.new(status: status, body: body)
    end

    def fail_with(symbol, error)
      @answers[symbol] = error
    end

    def get(url, params:)
      symbol = CGI.unescape(url.delete_prefix(YahooService::CHART_URL))
      @requests << { symbol: symbol, url: url, params: params }
      answer = @answers.fetch(symbol) { raise KeyError, "FakeYahooHttp has no answer for #{symbol}" }
      raise answer if answer.is_a?(Exception)

      answer
    end
  end
end
