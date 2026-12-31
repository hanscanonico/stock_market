# frozen_string_literal: true

module Charts
  # Where values stand in a box, in +height+ units from its top. The box never covers less than +least+, so that a calm
  # line looks calm.
  class Scale
    ROUND_STEPS = [1, 2, 5, 10].freeze
    FEWEST_VALUES = 3

    def initialize(values, least:, height:)
      low, high = values.minmax
      room = [(least - (high - low)) / 2.0, 0].max
      @range = (low - room)..(high + room)
      @height = height
    end

    def height_of(value)
      return @height / 2 if @range.begin == @range.end

      ((@range.end - value) * @height / (@range.end - @range.begin)).round(1)
    end

    # Rounded, as 0.3 / (1/10) is 2.9999999999999996 in floats.
    def round_values(step)
      first, last = @range.minmax.map { |edge| (edge / step).round(6) }
      (first.ceil..last.floor).map { |count| count * step }
    end

    # Between round values that cut the range in +most+ parts or fewer, or the next finer step where few are left.
    def round_step(most)
      part = (@range.end - @range.begin) / most.to_f
      power = 10**Math.log10(part).floor
      place = ROUND_STEPS.index { |step| step * power >= part }
      step, finer = ROUND_STEPS.values_at(place, [place - 1, 0].max).map { it * power }
      round_values(step).size < FEWEST_VALUES && round_values(finer).size <= most + 1 ? finer : step
    end
  end
end
