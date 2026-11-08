# frozen_string_literal: true

module PriceSources
  # Sends each symbol the yahoo_ruby_client feature covers to the Ruby client, every other one to yfinance
  # (ADR 0010, ADR 0011).
  class RolloutService
    FEATURE = :yahoo_ruby_client

    def initialize(ruby: YahooService.new, python: YfinanceService.new)
      @ruby = ruby
      @python = python
    end

    def fetch(symbol:, since:)
      source_for(symbol).fetch(symbol: symbol, since: since)
    end

    def name_for(symbol)
      source_for(symbol).name_for(symbol)
    end

    private

    def source_for(symbol)
      Flipper.enabled?(FEATURE, Flipper::Actor.new(symbol)) ? @ruby : @python
    end
  end
end
