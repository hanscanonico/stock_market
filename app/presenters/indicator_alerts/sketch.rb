# frozen_string_literal: true

module IndicatorAlerts
  # The past year of what an alert watches, beside what it waits for, at the size of a row.
  class Sketch
    WIDTH = LiveQuotes::DayChart::WIDTH
    HEIGHT = LiveQuotes::DayChart::HEIGHT
    # Finer than the lowest and the highest of a week can't be seen.
    WEEK = 5

    # +series+ are values by date, oldest first: what moves, then what it is compared with.
    # +marked_on+ is a day of the first one, its last if left out.
    def initialize(series, level: nil, priced: false, marked_on: nil)
      @series = series
      @level = level
      @priced = priced
      @marked_on = marked_on || dates.last
    end

    def lines = @series.map { |values| through(values) }
    def level = (height_of(@level) if @level)

    # % across the box, and down. Nil if the first line starts after that day.
    def mark
      return if @marked_on < dates.first

      index = dates.index { |date| date >= @marked_on } || (dates.size - 1)
      [across(index) * 100 / WIDTH, height_of(@series.first.values[index]) * 100 / HEIGHT]
    end

    private

    def dates = @dates ||= @series.first.keys

    def through(values)
      points = dates.each_with_index.filter_map { |date, index| [index, values[date]] if values[date] }
      extremes = points.each_slice(WEEK).flat_map { |week| week.minmax_by(&:last).sort }
      drawn = [points.first, *extremes, points.last].uniq
      drawn.map { |index, value| "#{across(index)},#{height_of(value)}" }.join(" ")
    end

    def across(index) = (index * WIDTH / (dates.size - 1).to_f).round
    def height_of(value) = scale.height_of(value).round

    def scale
      @scale ||= Charts::Scale.new([*@series.flat_map(&:values), @level].compact, least: least_range, height: HEIGHT)
    end

    def least_range = @priced ? @series.first.values.last.abs * ConditionChart::LEAST_RANGE : 0
  end
end
