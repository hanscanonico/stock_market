# frozen_string_literal: true

module Milestones
  # For each level, the time from its first close above to the last close below, in % of the time the chart covers.
  class Spans
    Span = Data.define(:level, :start, :size)

    YEAR_STEPS = [1, 2, 5, 10, 20].freeze
    MOST_YEARS = 5

    def initialize(milestones, last_date:)
      @milestones = milestones
      @days = milestones.map(&:reached_on).min..last_date
    end

    # Highest level first, like the table.
    def spans
      @milestones.reverse.map do |milestone|
        start, finish = [milestone.reached_on, milestone.last_below_on || milestone.reached_on].map { place(it) }
        Span.new(level: milestone.level, start: start, size: (finish - start).round(1))
      end
    end

    # {year => where its January 1 stands}
    def years = @years ||= named_years.index_with { |year| place(Date.new(year)) }

    private

    def named_years
      firsts = ((@days.begin.year + 1)..@days.end.year)
      step = YEAR_STEPS.find { |size| firsts.count { (it % size).zero? } <= MOST_YEARS }
      firsts.select { (it % step).zero? }
    end

    def place(date) = ((date - @days.begin) * 100.0 / (@days.end - @days.begin)).round(1)
  end
end
