# frozen_string_literal: true

module Assets
  # The last day that moved as much as +change+ in the same direction, if that was long enough before +on+.
  class LargestMoveSinceService
    include Callable
    include CachedRead

    LEAST_PERCENT = 1.0
    LONG_AGO = 1.month
    # A newcomer's first weeks would all set records.
    MIN_HISTORY = 1.year
    # Two closes further apart have missing days between them.
    MOST_DAYS_APART = 10

    # Without a +change+ no day has moved as much since +date+, the first of our closes.
    Since = Data.define(:date, :change)

    def initialize(asset:, change:, on:)
      @asset = asset
      @change = change&.round(2)
      @on = on
    end

    def call
      return if @change.nil? || @change.abs < LEAST_PERCENT || newcomer?

      date, change = last_as_large
      Since.new(date: date || first_date, change: change) if date.nil? || date <= @on - LONG_AGO
    end

    private

    def newcomer? = first_date.nil? || first_date > @on - MIN_HISTORY
    def first_date = history.fetch(:first_date)

    def last_as_large
      moves = history.fetch(@change.negative? ? :falls : :rises)
      moves.find { |date, change| date < @on && change.abs >= @change.abs }
    end

    # An open page asks every 15 seconds, and the S&P 500 has a century of closes.
    def history
      @history ||= cache_read("largest_moves", @asset.cache_fingerprint) do
        closes = @asset.asset_values.where("close > 0").order(:date).pluck(:date, :close)
        falls, rises = moves(closes).reverse.partition { |_date, change| change.negative? }
        { first_date: closes.first&.first, falls: larger_and_larger(falls), rises: larger_and_larger(rises) }
      end
    end

    def moves(closes)
      closes.each_cons(2).filter_map do |(date_before, before), (date, close)|
        [date, (((close / before) - 1) * 100).round(2).to_f] if date - date_before <= MOST_DAYS_APART
      end
    end

    # From the newest day back, those that no later day exceeds: the only ones a "since" can name.
    def larger_and_larger(moves)
      moves.each_with_object([]) { |move, kept| kept << move if kept.empty? || move.last.abs >= kept.last.last.abs }
    end
  end
end
