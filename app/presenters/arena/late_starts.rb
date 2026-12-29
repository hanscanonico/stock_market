# frozen_string_literal: true

module Arena
  # What the same rules made from a few later days, beside holding the benchmark from each of them.
  class LateStarts
    FAR_APART = 1.25

    def initialize(starts:, first_day:, benchmark:)
      @days = starts.map(&:first)
      @values = starts.map(&:last)
      @first_day = first_day
      @benchmark = benchmark
    end

    def low = @values.min
    def high = @values.max
    def count = @values.size
    def days = (@days.last.to_date - @first_day.to_date).to_i

    # One each, against holding from the same day; nil without a benchmark.
    def verdicts
      last_day = @benchmark.last&.first&.to_date
      held&.zip(@values, @days)&.map do |amount, value, day|
        LevelWithHolding.compare(value, amount, days: (last_day - day.to_date).to_i)
      end
    end

    # Beside holding too, whose own result moves with the first day.
    def far_apart?
      beside = held&.zip(@values)&.map { |amount, value| value.fdiv(amount) }
      [@values, beside].compact.all? { |ends| ends.max > ends.min * FAR_APART }
    end

    private

    def held = @held ||= (@days.map { |day| held_from(day) } if @benchmark.any?)

    def held_from(day)
      (Backtest::STAKE * @benchmark.last.last).fdiv(@benchmark.take_while { |date, _| date <= day }.last.last)
    end
  end
end
