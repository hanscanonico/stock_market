# frozen_string_literal: true

module Arena
  # What the same rules made from a few later days, beside holding the benchmark from each of them.
  class LateStarts
    FAR_APART = 1.25

    def initialize(starts:, first_day:, benchmark:)
      @days = starts.map(&:first)
      @values = starts.map(&:last)
      @first_day = first_day
      @held = (@days.map { |day| held_from(day, benchmark) } if benchmark.any?)
    end

    def low = @values.min
    def high = @values.max
    def count = @values.size
    def days = (@days.last.to_date - @first_day.to_date).to_i

    # How many made more than holding; nil without a benchmark.
    def ahead = @held&.zip(@values)&.count { |held, value| value.round > held.round }

    # Beside holding too, whose own result moves with the first day.
    def far_apart?
      beside = @held&.zip(@values)&.map { |held, value| value.fdiv(held) }
      [@values, beside].compact.all? { |ends| ends.max > ends.min * FAR_APART }
    end

    private

    def held_from(day, benchmark)
      (Backtest::STAKE * benchmark.last.last).fdiv(benchmark.take_while { |date, _| date <= day }.last.last)
    end
  end
end
