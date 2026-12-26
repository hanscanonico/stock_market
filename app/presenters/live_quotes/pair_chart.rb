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

    Line = Data.define(:symbol, :change, :points, :end_across, :end_height, :label_height)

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
      @lines ||= @prices.zip(changes, end_heights, label_heights).map do |live, course, end_height, label_height|
        points = course.map { |at, change| "#{across(at)},#{height_of(change)}" }.join(" ")
        Line.new(symbol: live.asset.symbol, change: course.last.last.round(2), points:,
                 end_across: percent_across(course.last.first), end_height:, label_height:)
      end
    end

    # The names stand beside the newest price, wherever the session is.
    def names_across = lines.map(&:end_across).max

    # Of each moment: % across the box, time and the change of each.
    def readings
      times = changes.flatten(1).map(&:first).uniq.sort
      times.map do |at|
        [percent_across(at), starts_at + (at - starts_at.to_i), changes.map { |course| change_at(course, at) }]
      end
    end

    private

    def changes = @changes ||= @charts.map(&:changes)

    # Nil before the first trade of the day.
    def change_at(course, moment) = course.rfind { |at, _| at <= moment }&.last&.round(2)

    def end_heights = @end_heights ||= changes.map { |course| height_of(course.last.last) }

    # Inside the box, and one above the other when the lines end close together.
    def label_heights
      half = LABEL_HEIGHT / 2
      first, second = inside = end_heights.map { it.clamp(half, HEIGHT - half) }
      return inside if (first - second).abs >= LABEL_HEIGHT

      middle = ((first + second) / 2).clamp(LABEL_HEIGHT, HEIGHT - LABEL_HEIGHT)
      apart = [middle - half, middle + half]
      end_heights.first <= end_heights.last ? apart : apart.reverse
    end

    def percent_across(at) = across(at) * 100 / WIDTH

    def across(at)
      ((at - starts_at.to_i) * WIDTH / (ends_at - starts_at)).clamp(0, WIDTH).round(1)
    end

    def height_of(change) = scale.height_of(change)

    def scale
      @scale ||= Charts::Scale.new([0, *changes.flatten(1).map(&:last)], least: LEAST_RANGE, height: HEIGHT)
    end
  end
end
