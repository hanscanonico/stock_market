# frozen_string_literal: true

module Screeners
  # Every ready-made screen's matches among US stocks at the last session, read in one pass over their bars.
  class ReadyScreensService
    include Callable
    include CachedRead

    Match = Data.define(:symbol, :name, :value, :price, :change_percent)
    Result = Data.define(:session_date, :matches)

    def call
      cache_read("ready_screens", Assets::UsSession.last_sync_finished_at&.to_i, ReadyScreen::ALL) do
        Result.new(session_date: session.date, matches: session.date ? matches : {})
      end
    end

    private

    def session
      @session ||= Assets::UsSession.new
    end

    # { slug => [Match] }
    def matches
      criteria = ReadyScreen::ALL.index_with(&:criteria)
      held = session.matches(criteria.values)

      criteria.to_h do |screen, condition|
        [screen.slug, screen.sort(held.fetch(condition).map { |stock, value| match(stock, value) })]
      end
    end

    def match(stock, value)
      Match.new(symbol: stock.symbol, name: stock.processed_name, value: value, price: stock.current_price,
                change_percent: stock.daily_change_percent)
    end
  end
end
