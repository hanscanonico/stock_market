# frozen_string_literal: true

module LiveQuotes
  # The last twelve months of an asset, up to its price of the moment: what it returned, and a line for a list.
  class YearChart
    # A share of the first close, so that a pegged currency looks flat.
    LEAST_RANGE = 0.1

    # The block gives the closes in between, by date: only the line reads them.
    def initialize(live:, start:, first_close:, &closes)
      @live = live
      @start = start
      @first_close = first_close
      @closes = closes
    end

    def in_points? = @live.asset.rate?

    def change
      move = PriceChange.new(first_price: @first_close, last_price: price)
      in_points? ? move.points : move.percent_change
    end

    # In whole units: finer ones can't be seen at the size of a list, and make its page a third heavier.
    def sketch = points.map { |date, close| "#{across(date)},#{scale.height_of(close).round}" }.join(" ")

    def previous_close_height = scale.height_of(@first_close)

    private

    def newest_close = @newest_close ||= @live.newest_close
    def date = newest_close.first
    def price = newest_close.last

    def points
      @points ||= [[@start, @first_close], *@closes.call.select { |on, _| on < date }, [date, price]]
    end

    def across(on) = (on.jd - @start.jd) * DayChart::WIDTH / (date.jd - @start.jd)

    def scale
      @scale ||= Charts::Scale.new(points.map(&:last), least: @first_close * LEAST_RANGE, height: DayChart::HEIGHT)
    end
  end
end
