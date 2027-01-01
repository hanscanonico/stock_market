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
    # +earlier+ holds the runs before the current one that lasted longer than every later one in their direction.
    Unit = Data.define(:current, :earlier, :rises, :falls) do
      def ranks = Array.new([rises.size, falls.size].max) { |index| [rises[index], falls[index]] }

      # The latest that lasted at least as long as +streak+.
      def before(streak)
        earlier.find { |run| run.direction == streak.direction && run.length >= streak.length }
      end
    end
    # +years+ has the lengths of the longest runs of days that ended in each: { 1987 => [rises, falls] }.
    Result = Data.define(:first_date, :last_date, :units, :years)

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
      bars = closes_since_last_hole(asset, from: @from)
      return if bars.size < 2

      runs = UNITS.index_with { |unit| streaks(period_closes(bars, unit)) }
      Result.new(first_date: bars.first.first, last_date: bars.last.first,
                 units: runs.transform_values { |streaks| summarize(streaks) }, years: years(runs[:day]))
    end

    def years(streaks)
      streaks.group_by { |streak| streak.last_date.year }.transform_values do |runs|
        [1, -1].map { |direction| runs.select { |run| run.direction == direction }.map(&:length).max || 0 }
      end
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
      Unit.new(current: current, earlier: earlier(current ? streaks[...-1] : streaks), rises: rises, falls: falls)
    end

    def longest(streaks) = streaks.max_by(KEPT) { |streak| [streak.length, streak.last_date] }

    def earlier(streaks)
      streaks.reverse.group_by(&:direction).values.flat_map do |runs|
        runs.each_with_object([]) { |run, kept| kept << run if kept.empty? || run.length > kept.last.length }
      end
    end
  end
end
