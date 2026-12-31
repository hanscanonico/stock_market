# frozen_string_literal: true

module Assets
  class ExtremesService
    include Callable
    include ArticleDataQueries
    include PeriodCloses

    KEPT = 10
    REBOUND_DAYS = 30

    # +date+ is the last session of the period.
    Move = Data.define(:date, :change)
    Extremes = Data.define(:worst, :best) do
      def ranks = Array.new([worst.size, best.size].max) { |index| [worst[index], best[index]] }

      # The place that +change+ would take: [:worst, 4].
      def rank_of(change)
        return if change.nil? || change.zero?

        side = change.negative? ? :worst : :best
        rank = public_send(side).count { |move| move.change.abs >= change.abs } + 1
        [side, rank] if rank <= KEPT
      end
    end
    # +rebounds+ counts the best days that came close to one of the worst, once both lists are full.
    Result = Data.define(:first_date, :last_date, :periods, :past_year, :rebounds, :years)

    def initialize(symbol:, from: nil)
      @symbol = symbol
      @from = from
    end

    def call
      asset = find_assets([@symbol]).first
      cached("extremes", [asset], @symbol, @from) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @bars = closes_since_last_hole(asset, from: @from)
      return if @bars.size < 2

      periods = PERIODS.keys.index_with { |period| extremes(moves(period)) }
      Result.new(first_date: @bars.first.first, last_date: @bars.last.first, periods: periods,
                 past_year: past_year, rebounds: rebounds(periods[:day]), years: years)
    end

    def moves(period)
      (@moves ||= {})[period] ||= period_closes(@bars, period).each_cons(2).map do |(_, before), (date, close)|
        Move.new(date: date, change: ((close / before) - 1) * 100)
      end
    end

    def extremes(moves)
      falls, rises = moves.reject { |move| move.change.zero? }.partition { |move| move.change.negative? }
      Extremes.new(worst: falls.min_by(KEPT, &:change), best: rises.max_by(KEPT, &:change))
    end

    def past_year
      extremes(moves(:day).select { |move| move.date > @bars.last.first << 12 })
    end

    # The days of each calendar year.
    def years = moves(:day).group_by { |move| move.date.year }.transform_values { |moves| extremes(moves) }

    def rebounds(days)
      return unless days.to_h.values.all? { |moves| moves.size == KEPT }

      days.best.count { |best| days.worst.any? { |worst| (best.date - worst.date).abs <= REBOUND_DAYS } }
    end
  end
end
