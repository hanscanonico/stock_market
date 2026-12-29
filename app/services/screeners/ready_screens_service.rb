# frozen_string_literal: true

module Screeners
  # Every ready-made screen's matches among US stocks at the last session, read in one pass over their bars.
  class ReadyScreensService
    include Callable
    include CachedUntilStockSync

    # Those that can come to match in a day: nine crossings in ten start from the 100 nearest (ADR 0026).
    NEAR = 100
    # Fewer make a poor example.
    ENOUGH_MATCHES = 3

    Match = Data.define(:symbol, :name, :value)
    # +matches+ is { slug => [Match] } and +near+ { slug => [symbol] }, the nearest to matching first.
    Result = Data.define(:session_date, :stocks_count, :matches, :near) do
      def initialize(stocks_count: 0, near: {}, **) = super

      def count(screen) = matches.fetch(screen.slug, []).size

      # Nil on a day when no stock matches.
      def example
        ReadyScreen::ALL.find { count(it) >= ENOUGH_MATCHES } || ReadyScreen::ALL.find { count(it).positive? }
      end
    end

    def call
      found = cache_until_stock_sync("ready_screens", ReadyScreen::ALL) do
        session.date ? result : Result.new(session_date: nil, matches: {})
      end
      found.with(matches: still_followed(found.matches))
    end

    private

    def session
      @session ||= Assets::UsSession.new
    end

    # The matches are kept until the next sync, and an asset can go in the meantime.
    def still_followed(matches)
      followed = Asset.where(symbol: matches.values.flatten.map(&:symbol)).pluck(:symbol).to_set
      matches.transform_values { |found| found.select { |match| followed.include?(match.symbol) } }
    end

    def result
      stocks = session.stocks.in_search_order.to_a
      criteria = ReadyScreen::ALL.index_with(&:criteria)
      answers = session.answers(criteria.values, among: stocks)
      matches = {}
      near = {}
      criteria.each do |screen, condition|
        held, others = answers.fetch(condition).partition { |_, answer, _| answer.holds? }
        matches[screen.slug] = screen.sort(held.map { |stock, answer, _| match(stock, answer) })
        near[screen.slug] = nearest(screen, others)
      end
      Result.new(session_date: session.date, stocks_count: stocks.size, matches: matches, near: near)
    end

    # From a threshold, points of the indicator find more of them than its usual daily moves do (ADR 0026).
    def nearest(screen, others)
      gaps = others.filter_map do |stock, answer, distance|
        gap = screen.threshold ? answer.value && (answer.value - screen.threshold).abs : distance
        [gap, stock.symbol] if gap
      end
      gaps.min(NEAR).map(&:last)
    end

    def match(stock, answer) = Match.new(symbol: stock.symbol, name: stock.processed_name, value: answer.value)
  end
end
