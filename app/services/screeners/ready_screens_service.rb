# frozen_string_literal: true

module Screeners
  # Every ready-made screen's matches among US stocks at the last session, read in one pass over their bars.
  class ReadyScreensService
    include Callable
    include CachedRead

    Match = Data.define(:symbol, :name, :value, :price, :change_percent)
    Result = Data.define(:session_date, :matches)
    # Part of the cache key: an entry stored before a deploy that changes these members can't be read back.
    CACHED_SHAPE = [Match, Result].map(&:members).freeze

    def call
      cache_read("ready_screens", Assets::UsSession.last_sync_finished_at&.to_i, ReadyScreen::ALL, CACHED_SHAPE) do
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
      stocks = session.stocks.to_a
      answers = Indicators::ConditionEvaluationService.answers(criteria.values.product(stocks))

      criteria.to_h do |screen, condition|
        held = stocks.select { |stock| answers.fetch([condition, stock]).holds? }
        [screen.slug, screen.sort(held.map { |stock| match(stock, answers.fetch([condition, stock]).value) })]
      end
    end

    def match(stock, value)
      Match.new(symbol: stock.symbol, name: stock.processed_name, value: value, price: stock.current_price,
                change_percent: stock.daily_change_percent)
    end
  end
end
