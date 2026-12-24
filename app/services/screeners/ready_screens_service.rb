# frozen_string_literal: true

module Screeners
  # Every ready-made screen's matches among US stocks at the last session, read in one pass over their bars.
  class ReadyScreensService
    include Callable
    include CachedUntilStockSync

    # Those that can come to match in a day: nine crossings in ten start from the 100 nearest RSIs.
    NEAR = 100

    Match = Data.define(:symbol, :name, :value)
    # +matches+ is { slug => [Match] } and +near+ { slug => [symbol] }, the nearest to the threshold first.
    Result = Data.define(:session_date, :matches, :near) do
      def initialize(near: {}, **) = super
    end

    def call
      cache_until_stock_sync("ready_screens", ReadyScreen::ALL) do
        session.date ? result : Result.new(session_date: nil, matches: {})
      end
    end

    private

    def session
      @session ||= Assets::UsSession.new
    end

    def result
      criteria = ReadyScreen::ALL.index_with(&:criteria)
      answers = session.answers(criteria.values)
      matches = {}
      near = {}
      criteria.each do |screen, condition|
        held, others = answers.fetch(condition).partition { |_, answer| answer.holds? }
        matches[screen.slug] = screen.sort(held.map { |stock, answer| match(stock, answer) })
        near[screen.slug] = nearest(screen, others)
      end
      Result.new(session_date: session.date, matches: matches, near: near)
    end

    def nearest(screen, others)
      others.select { |_, answer| answer.value }
            .min_by(NEAR) { |stock, answer| [(answer.value - screen.threshold).abs, stock.symbol] }
            .map { |stock, _| stock.symbol }
    end

    def match(stock, answer) = Match.new(symbol: stock.symbol, name: stock.processed_name, value: answer.value)
  end
end
