# frozen_string_literal: true

module Arena
  # How sure a figure worked out over some days is, from redrawing those days at random: results of the same day rise
  # and fall together, so the days are drawn, not the results (docs/adr/0061-first-purchases-kept.md).
  class DrawnDays
    # Under it, leaving one day out leaves too few to test anything (docs/adr/0061-first-purchases-kept.md).
    ENOUGH = 6
    DRAWS = 2_000
    SEED = 1
    # Of the draws, the share left out at each end of the range.
    TAIL = 0.05

    # +days+: each day's totals, added up member by member over the days drawn; +figure+ turns those sums into the
    # figure, or nil for a draw that has none.
    def initialize(days, &figure)
      @days = days
      @figure = figure
    end

    # The range that holds 9 draws in 10 of the figure.
    def range(days = @days)
      random = Random.new(SEED)
      draws = Array.new(DRAWS) { @figure.call(draw(days, random)) }.compact.sort
      [draws[(draws.size * TAIL).floor], draws[(draws.size * (1 - TAIL)).ceil - 1]]
    end

    # :below or :above zero only if the range is wholly there, with all the days and with any one left out in turn.
    def side
      found = side_of(*range)
      return found if found == :unclear
      return :unclear if @days.size < ENOUGH

      held = @days.each_index.all? { |out| side_of(*range(@days.reject.with_index { |_, i| i == out })) == found }
      held ? found : :unclear
    end

    private

    def draw(days, random)
      sums = Array.new(days.first.size, 0)
      days.size.times { days[random.rand(days.size)].each_with_index { |value, i| sums[i] += value } }
      sums
    end

    def side_of(low, high)
      return :unclear if low.nil?

      if high.round(1).negative? then :below
      elsif low.round(1).positive? then :above
      else :unclear
      end
    end
  end
end
