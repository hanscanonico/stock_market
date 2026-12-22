# frozen_string_literal: true

module Indicators
  # The US stocks that would have set off each example alert at the last session.
  class AlertExamplesService
    include Callable
    include CachedRead

    Match = Data.define(:symbol, :name, :value)
    Result = Data.define(:session_date, :matches)
    # Part of the cache key: an entry stored before a deploy that changes these members can't be read back.
    CACHED_SHAPE = [Match, Result].map(&:members).freeze

    def call
      cache_read("alert_examples", Assets::UsSession.last_sync_finished_at&.to_i, AlertExample::ALL, CACHED_SHAPE) do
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
