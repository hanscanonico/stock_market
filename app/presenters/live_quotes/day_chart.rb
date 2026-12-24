# frozen_string_literal: true

module LiveQuotes
  # The line of a price since its session opened, drawn in a box of WIDTH by HEIGHT.
  class DayChart
    WIDTH = 300
    HEIGHT = 100
    FEWEST_POINTS = 3
    SHORTEST = 10.minutes
    # A share of the price: the height of the box is never less, so that a calm day looks calm.
    LEAST_RANGE = 0.004
    # Small charts have room for the low and the high of every half-hour.
    SKETCHED = 6

    attr_reader :change

    delegate :previous_close, :price, to: :@quote

    # +change+ is the one written beside the chart: once the close is stored, no longer the quote's own.
    def initialize(quote, change: 0)
      @quote = quote
      @change = change
    end

    def period = :day
    def edges = :clock
    def day_starts = []

    # Points left from an earlier session say nothing of this price. The source's last one can be the price itself, so
    # their number goes up and down: a rule on it alone would show a chart, then take it away.
    def drawable?
      prices.size >= FEWEST_POINTS && points.last.first - points.first.first >= SHORTEST &&
        at_exchange(@quote.drawn_until).to_date == @quote.local_time.to_date
    end

    def date = @quote.local_time.to_date
    def prices = points.map(&:last)
    def changes = points.map { |at, price| [at, ((price / previous_close) - 1) * 100] }
    def line = through(points)

    def sketch
      extremes = points.each_slice(SKETCHED).flat_map { |slice| slice.minmax_by(&:last).sort }
      through([points.first, *extremes, points.last].uniq)
    end

    # Of each price: % across the box, % down, time and itself.
    def readings
      points.map { |at, price| [across(at) * 100 / WIDTH, height_of(price) * 100 / HEIGHT, at_exchange(at), price] }
    end

    def previous_close_height = height_of(previous_close)
    def first_price = prices.first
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
      return HEIGHT / 2 if heights.begin == heights.end

      ((heights.end - price) * HEIGHT / (heights.end - heights.begin)).round(1)
    end

    def heights
      @heights ||= begin
        low, high = [*prices, previous_close].minmax
        room = [((previous_close.abs * LEAST_RANGE) - (high - low)) / 2, 0].max
        (low - room)..(high + room)
      end
    end
  end
end
