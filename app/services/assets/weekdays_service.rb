# frozen_string_literal: true

module Assets
  class WeekdaysService
    include Callable
    include ArticleDataQueries

    # Monday to Friday, as Date#wday counts them.
    WEEKDAYS = (1..5)
    RECENT_YEARS = [20, 10].freeze

    Window = Data.define(:weekdays, :all_days) do
      def best = averages.max_by(&:last).first
      def worst = averages.min_by(&:last).first
      def average(weekday) = averages.fetch(weekday)
      def gap = average(best) - average(worst)

      private

      def averages = weekdays.transform_values(&:average)
    end
    # +windows+ starts with the whole history, then the last RECENT_YEARS. +usual_move+ ignores the direction.
    Result = Data.define(:first_date, :last_date, :windows, :usual_move)

    # The first change is that of the session after +from+, and the last that of +to+.
    def initialize(symbol:, from: nil, to: nil)
      @symbol = symbol
      @from = from
      @to = to
    end

    def call
      asset = find_assets([@symbol]).first
      cached("weekdays", [asset], @symbol, @from, @to) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @bars = closes_since_last_hole(asset, from: @from)
      @bars = @bars.take_while { |date, _| date <= @to } if @to
      windows = [moves, *RECENT_YEARS.map { |years| moves_over(years) }].map { |changes| window(changes) }
      return unless windows.all?

      Result.new(first_date: @bars.first.first, last_date: @bars.last.first, windows: windows,
                 usual_move: moves.sum { |_, change| change.abs } / moves.size)
    end

    def moves
      @moves ||= @bars.each_cons(2).map { |(_, before), (date, close)| [date, ((close / before) - 1) * 100] }
                      .select { |date, _| WEEKDAYS.cover?(date.wday) }
    end

    def moves_over(years) = moves.select { |date, _| date > @bars.last.first.years_ago(years) }

    # Nothing to compare until each weekday has a session.
    def window(moves)
      changes = moves.group_by { |date, _| date.wday }.transform_values { |days| days.map(&:last) }
      return if changes.size < WEEKDAYS.count

      Window.new(weekdays: WEEKDAYS.index_with { |weekday| ChangeSummary.of(changes.fetch(weekday)) },
                 all_days: ChangeSummary.of(moves.map(&:last)))
    end
  end
end
