# frozen_string_literal: true

module Charts
  # Days across a box, in % of its width, and a few round years to write under it.
  class TimeAxis
    WIDTH = 100.0
    MOST_YEARS = 7
    YEAR_STEPS = [1, 2, 5, 10, 20].freeze

    def initialize(first, last)
      @first = first
      @last = last
    end

    def across(date) = ((date - @first) * WIDTH / [@last - @first, 1].max).to_f.round(1)

    # [[year, % across]]
    def years
      span = (@first.year + 1)..@last.year
      step = YEAR_STEPS.find { |years| span.count <= years * MOST_YEARS } || YEAR_STEPS.last
      span.select { |year| (year % step).zero? }.map { |year| [year, across(Date.new(year))] }
    end
  end
end
