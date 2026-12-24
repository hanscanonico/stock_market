# frozen_string_literal: true

module LiveQuotes
  # The line of a price since its session opened, drawn in a box of WIDTH by HEIGHT.
  class DayChart
    WIDTH = 300
    HEIGHT = 100
    FEWEST_POINTS = 3
    # Small charts have room for one price in three, every 15 minutes.
    SKETCHED = 3

    delegate :previous_close, :price, to: :@quote

    def initialize(quote)
      @quote = quote
    end

    def period = :day
    def edges = :clock
    def day_starts = []

    # Points left from an earlier session say nothing of this price.
    def drawable?
      prices.size > FEWEST_POINTS && at_exchange(@quote.drawn_until).to_date == @quote.local_time.to_date
    end

    def prices = points.map(&:last)
    def line = through(points)
    def sketch = through(points.each_slice(SKETCHED).map(&:last))
    def previous_close_height = height_of(previous_close)
    def first_price = prices.first
    def falling? = price < previous_close
    def starts_at = at_exchange(span.begin)
    def ends_at = at_exchange(span.end)

    private

    def through(points) = points.map { |at, price| "#{across(at)},#{height_of(price)}" }.join(" ")
    def at_exchange(seconds) = Time.zone.at(seconds).in_time_zone(@quote.zone)

    def points
      @points ||= @quote.points.to_a.select { |at, _| at < @quote.at.to_i } << [@quote.at.to_i, @quote.price]
    end

    # The whole session, so the line grows towards the closing time. Before the opening, the source still
    # gives the last session with the hours of the next one.
    def span
      session = @quote.opens_at.to_i..@quote.closes_at.to_i
      session.cover?(points.first.first) ? session : (points.first.first..points.last.first)
    end

    def across(at) = ((at - span.begin) * WIDTH / (span.end - span.begin).to_f).clamp(0, WIDTH).round(1)

    def height_of(price)
      low, high = [*prices, previous_close].minmax
      return HEIGHT / 2 if low == high

      ((high - price) * HEIGHT / (high - low)).round(1)
    end
  end
end
