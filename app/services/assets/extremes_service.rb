# frozen_string_literal: true

module Assets
  class ExtremesService
    include Callable
    include ArticleDataQueries

    KEPT = 10
    PERIODS = { day: :itself, week: :beginning_of_week, month: :beginning_of_month, year: :beginning_of_year }.freeze
    REBOUND_DAYS = 30

    # +date+ is the last session of the period.
    Move = Data.define(:date, :change)
    Extremes = Data.define(:worst, :best) do
      def ranks = Array.new([worst.size, best.size].max) { |index| [worst[index], best[index]] }
    end
    # +rebounds+ counts the best days that came close to one of the worst, once both lists are full.
    Result = Data.define(:first_date, :last_date, :periods, :past_year, :rebounds)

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
      @bars = contiguous_segments(closes_between(asset, @from, Date.current)).last || []
      return if @bars.size < 2

      periods = PERIODS.keys.index_with { |period| extremes(moves(period)) }
      Result.new(first_date: @bars.first.first, last_date: @bars.last.first, periods: periods,
                 past_year: past_year, rebounds: rebounds(periods[:day]))
    end

    def moves(period)
      ends = @bars.to_h { |date, close| [date.public_send(PERIODS.fetch(period)), [date, close]] }.values
      ends.pop unless period == :day # only a later close proves that a period is over
      ends.each_cons(2).map { |(_, before), (date, close)| Move.new(date: date, change: ((close / before) - 1) * 100) }
    end

    def extremes(moves)
      falls, rises = moves.reject { |move| move.change.zero? }.partition { |move| move.change.negative? }
      Extremes.new(worst: falls.min_by(KEPT, &:change), best: rises.max_by(KEPT, &:change))
    end

    def past_year
      extremes(moves(:day).select { |move| move.date > @bars.last.first << 12 })
    end

    def rebounds(days)
      return unless days.to_h.values.all? { |moves| moves.size == KEPT }

      days.best.count { |best| days.worst.any? { |worst| (best.date - worst.date).abs <= REBOUND_DAYS } }
    end
  end
end
