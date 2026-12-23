# frozen_string_literal: true

module LiveQuotes
  # An asset's price as its source last gave it, and the session it belongs to. +zone+ is the exchange's own.
  # +points+ are the session's prices, [seconds, price], as fetched at +drawn_at+, or nil if nobody asked for them.
  Quote = Data.define(:symbol, :price, :previous_close, :low, :high, :points, :drawn_at,
                      :at, :zone, :opens_at, :closes_at, :fetched_at) do
    def initialize(low: nil, high: nil, points: nil, drawn_at: nil, **) = super

    def drawn_until = points&.last&.first.to_i

    # A quote refreshed for a list keeps the points it had.
    def undrawn?(now) = drawn_at.nil? || (trading?(now) && drawn_at < now - Quote::DRAWN_FOR)

    def local_time = at.in_time_zone(zone)

    # Rates move in points, everything else in percent.
    def change(points: false)
      points ? price - previous_close : ((price / previous_close) - 1) * 100
    end

    def status(now)
      return :closed unless trading?(now) && at >= opens_at && at < closes_at

      at < now - Quote::LIVE_WITHIN ? :delayed : :live
    end

    # Delayed exchanges send their last prices after the close.
    def trading?(now) = now.between?(opens_at, closes_at + Quote::LONGEST_DELAY)

    # Too early for a line, all the more so on a delayed exchange.
    def just_opened?(now) = now.between?(opens_at, opens_at + Quote::SLOWEST_START)

    def stale?(now) = fetched_at < now - (trading?(now) ? Quote::FRESH_FOR : Quote::CLOSED_FRESH_FOR)
  end

  Quote::LIVE_WITHIN = 2.minutes
  Quote::LONGEST_DELAY = 30.minutes
  Quote::SLOWEST_START = 45.minutes
  Quote::FRESH_FOR = 10.seconds
  Quote::DRAWN_FOR = 5.minutes
  Quote::CLOSED_FRESH_FOR = 10.minutes
end
