# frozen_string_literal: true

module PriceSources
  # Mirrors Yahoo: an unknown symbol is no data, and only rows on or after `since` come back.
  class InMemory
    attr_reader :requests

    def initialize(name: "in_memory")
      @name = name
      @rows = {}
      @errors = {}
      @requests = []
    end

    def name_for(_symbol)
      @name
    end

    def add_rows(symbol, rows)
      @rows[symbol] = rows
    end

    def fail_with(symbol, error)
      @errors[symbol] = error
    end

    def fetch(symbol:, since:)
      @requests << { symbol: symbol, since: since }
      raise @errors[symbol] if @errors.key?(symbol)

      rows = @rows.fetch(symbol) { raise NoDataError, "No data found for symbol: #{symbol}" }
      since ? rows.select { |row| !row[:date].is_a?(Date) || row[:date] >= since } : rows
    end
  end
end

module PriceSourceHelpers
  delegate :price_source, to: :"Assets::SyncService"

  def price_row(date, **overrides)
    { date: date, open: 100.0, high: 110.0, low: 90.0, close: 105.0, volume: 1000,
      dividends: 0.0, stock_splits: 0.0 }.merge(overrides)
  end
end

RSpec.configure do |config|
  config.include PriceSourceHelpers
  config.before { Assets::SyncService.price_source = PriceSources::InMemory.new }
end
