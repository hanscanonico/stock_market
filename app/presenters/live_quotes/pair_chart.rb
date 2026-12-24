# frozen_string_literal: true

module LiveQuotes
  # The session of two assets on one scale: the change of each since its own previous close, in percent.
  class PairChart
    WIDTH = DayChart::WIDTH
    HEIGHT = DayChart::HEIGHT
    # The height of the box is never less, in percentage points, so that a calm day looks calm.
    LEAST_RANGE = 0.4
    # Of a name and its figure, in % of the box: keep in sync with pair-chart.css.
    LABEL_HEIGHT = 24

    Line = Data.define(:symbol, :change, :points, :label_height)

    def initialize(prices)
      @prices = prices
      @charts = prices.map(&:day_chart)
    end

    # A share that hasn't traded today still has the line of its last session.
    def drawable? = @charts.all? && @charts.map(&:date).uniq.one?

    # Room is kept for a chart on its way, so that it doesn't push the page down.
    def expected? = !@charts.all? && @prices.all? { |live| live.day_chart || live.chart_expected? }

    # An empty chart explains itself once the source has answered. Until then, the page keeps what it shows.
    def missing? = expected? && @prices.any?(&:chart_missing?)
    def awaited? = expected? && !missing?

    def date = @charts.first.date
    def starts_at = @starts_at ||= @charts.map(&:starts_at).min
    def ends_at = @ends_at ||= @charts.map(&:ends_at).max
    def previous_close_height = height_of(0)

    def lines
      @lines ||= @prices.zip(changes, label_heights).map do |live, course, label_height|
        points = course.map { |at, change| "#{across(at)},#{height_of(change)}" }.join(" ")
        Line.new(symbol: live.asset.symbol, change: course.last.last.round(2), points:, label_height:)
      end
    end

    # Of each moment: % across the box, time and the change of each.
    def readings
      times = changes.flatten(1).map(&:first).uniq.sort
      times.map do |at|
        [across(at) * 100 / WIDTH, starts_at + (at - starts_at.to_i), changes.map { |course| change_at(course, at) }]
      end
    end

    private

    def changes = @changes ||= @charts.map(&:changes)

    # Nil before the first trade of the day.
    def change_at(course, moment) = course.rfind { |at, _| at <= moment }&.last&.round(2)

    # One above the other when the lines end close together.
    def label_heights
      first, second = ends = changes.map { |course| height_of(course.last.last) }
      return ends if (first - second).abs >= LABEL_HEIGHT

      half = LABEL_HEIGHT / 2
      middle = ((first + second) / 2).clamp(half, HEIGHT - half)
      first <= second ? [middle - half, middle + half] : [middle + half, middle - half]
    end

    def across(at)
      ((at - starts_at.to_i) * WIDTH / (ends_at - starts_at)).clamp(0, WIDTH).round(1)
    end

    def height_of(change) = ((heights.end - change) * HEIGHT / (heights.end - heights.begin)).round(1)

    def heights
      @heights ||= begin
        low, high = [0, *changes.flatten(1).map(&:last)].minmax
        room = [(LEAST_RANGE - (high - low)) / 2, 0].max
        (low - room)..(high + room)
      end
    end
  end
end
