# frozen_string_literal: true

module Indicators
  # The US stocks that would have set off each example alert at the last session.
  class AlertExamplesService
    include Callable
    include CachedUntilStockSync

    Match = Data.define(:symbol, :name, :value)
    Result = Data.define(:session_date, :matches)

    def call
      cache_until_stock_sync("alert_examples", AlertExample::ALL.to_h { |example| [example.key, example.params] }) do
        session = Assets::UsSession.new
        Result.new(session_date: session.date, matches: session.date ? matches(session) : {})
      end
    end

    private

    # { key => [Match] }
    def matches(session)
      conditions = AlertExample::ALL.index_with(&:condition)
      held = session.matches(conditions.values)

      conditions.to_h do |example, condition|
        found = held.fetch(condition).map do |stock, value|
          Match.new(symbol: stock.symbol, name: stock.processed_name, value: value)
        end
        [example.key, found.sort_by(&:symbol)]
      end
    end
  end
end
