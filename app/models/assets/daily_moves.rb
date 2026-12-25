# frozen_string_literal: true

module Assets
  # The changes of an asset on each day of a calendar it shares with others: none on a day without a price of its own.
  class DailyMoves
    SHORTEST = 120

    attr_reader :asset_id, :since, :start, :moves, :sums, :squares

    # +closes+ by date. The first one starts the series: it has nothing to be compared with.
    def initialize(asset_id, closes, days)
      @asset_id = asset_id
      @since = closes.keys.min
      @start = days.index(since) + 1
      @moves = changes(days.map { |day| closes[day] })
      @sums = totals_to_the_end { |move| move }
      @squares = totals_to_the_end { |move| move * move }
    end

    # Over the days both have, nil if they are few or if one of the two never moved.
    def correlation_with(other)
      from = [start, other.start].max
      count = moves.size - from
      return if count < SHORTEST

      spread = Math.sqrt(variation(from, count) * other.variation(from, count))
      ((products(other, from) - (sums[from] * other.sums[from] / count)) / spread) if spread.positive?
    end

    # Never below 0, which rounding could make of a series that hardly moved.
    def variation(from, count) = [squares[from] - ((sums[from]**2) / count), 0.0].max

    private

    def changes(closes)
      last = nil
      closes.map do |close|
        change = close && last ? Math.log(close / last) : 0.0
        last = close || last
        change
      end
    end

    def totals_to_the_end
      total = 0.0
      moves.reverse.map { |move| total += yield(move) }.reverse
    end

    # A plain loop: it runs for some 400,000 pairs.
    def products(other, from)
      others = other.moves
      total = 0.0
      while from < moves.size
        total += moves[from] * others[from]
        from += 1
      end
      total
    end
  end
end
