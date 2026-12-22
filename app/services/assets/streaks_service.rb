# frozen_string_literal: true

module Assets
  class StreaksService
    include Callable
    include ArticleDataQueries
    include PeriodCloses

    KEPT = 10
    UNITS = %i[day week month].freeze

    # +direction+ is 1 for rises and -1 for falls. +last_date+ is the last session of the run.
    Streak = Data.define(:direction, :length, :last_date, :change) do
      def rising? = direction.positive?
    end
    # +previous+ is the latest earlier run in the direction of the current one that lasted at least as long.
    Unit = Data.define(:current, :previous, :rises, :falls) do
      def ranks = Array.new([rises.size, falls.size].max) { |index| [rises[index], falls[index]] }
    end
    Result = Data.define(:first_date, :last_date, :units)

    def initialize(symbol:, from: nil)
      @symbol = symbol
      @from = from
    end

    def call
      asset = find_assets([@symbol]).first
      cached("streaks", [asset], @symbol, @from) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = contiguous_segments(closes_between(asset, @from, Date.current)).last || []
      return if bars.size < 2

      Result.new(first_date: bars.first.first, last_date: bars.last.first,
                 units: UNITS.index_with { |unit| summarize(streaks(period_closes(bars, unit))) })
    end

    # Unchanged closes end a run and stay in the list with a direction of 0, which no reader counts.
    def streaks(closes)
      moves = closes.each_cons(2).map { |(_, before), (date, close)| [close <=> before, date, before, close] }
      moves.chunk_while { |(before), (after)| before == after }.map do |run|
        Streak.new(direction: run.first.first, length: run.size, last_date: run.last[1],
                   change: ((run.last.last / run.first[2]) - 1) * 100)
      end
    end

    def summarize(streaks)
      current = streaks.last unless streaks.empty? || streaks.last.direction.zero?
      rises, falls = [1, -1].map { |direction| longest(streaks.select { |streak| streak.direction == direction }) }
      Unit.new(current: current, previous: (previous(streaks, current) if current), rises: rises, falls: falls)
    end

    def longest(streaks) = streaks.max_by(KEPT) { |streak| [streak.length, streak.last_date] }

    def previous(streaks, current)
      streaks[...-1].rfind { |streak| streak.direction == current.direction && streak.length >= current.length }
    end
  end
end
