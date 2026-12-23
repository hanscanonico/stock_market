# frozen_string_literal: true

module LiveQuotes
  # An asset's price as its source last gave it, and the session it belongs to. +zone+ is the exchange's own.
  Quote = Data.define(:symbol, :price, :previous_close, :at, :zone, :opens_at, :closes_at, :fetched_at) do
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

    def stale?(now) = fetched_at < now - (trading?(now) ? Quote::FRESH_FOR : Quote::CLOSED_FRESH_FOR)
  end

  Quote::LIVE_WITHIN = 2.minutes
  Quote::LONGEST_DELAY = 30.minutes
  Quote::FRESH_FOR = 10.seconds
  Quote::CLOSED_FRESH_FOR = 10.minutes
end
