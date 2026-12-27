# frozen_string_literal: true

module LiveQuotes
  # An asset's price as its source last gave it, and the session it belongs to. +zone+ is the exchange's own.
  # +points+ are the session's prices, [seconds, price], as fetched at +drawn_at+, or nil if nobody asked for them.
  Quote = Data.define(:symbol, :price, :previous_close, :low, :high, :volume, :points, :drawn_at,
                      :at, :zone, :opens_at, :closes_at, :extended, :fetched_at) do
    def initialize(low: nil, high: nil, volume: nil, points: nil, drawn_at: nil, extended: nil, **) = super

    def drawn_until = points&.last&.first.to_i

    # The source answers from several caches, so a later answer can hold an older price. One asked for a list has no
    # points, and those already known stay.
    def after(kept)
      known = [self, kept].compact
      known.max_by(&:at).with(
        fetched_at: fetched_at, drawn_at: known.filter_map(&:drawn_at).max,
        points: known.select(&:points).max_by(&:drawn_until)&.points,
        extended: ExtendedHours.latest(known.filter_map(&:extended))
      )
    end

    def undrawn?(now)
      drawn_at.nil? || (trading?(now) && drawn_at < now - Quote::DRAWN_FOR)
    end

    def extended_trading?(now) = extended.present? && extended.trading?(now) && !now.between?(opens_at, closes_at)
    def extended_stale?(now) = extended_trading?(now) && fetched_at < now - Quote::EXTENDED_FRESH_FOR

    # Fetched too long ago, while that trading went on.
    def extended_outdated?(now) = extended.trading?(fetched_at) && fetched_at < now - Board::KEPT_FOR

    # The source stamps the last value of an index up to four hours after the close.
    def local_time
      told, close = [at, closes_at].map { |time| time.in_time_zone(zone) }
      told.to_date == close.to_date ? [told, close].min : told
    end

    # The day whose close the price counts in: for currencies and futures, Monday's session starts on Sunday evening.
    def session_date = in_session? ? (closes_at - 1).in_time_zone(zone).to_date : local_time.to_date
    def in_session? = at >= opens_at && at < closes_at

    # Rates move in points, everything else in percent.
    def change(points: false)
      points ? price - previous_close : ((price / previous_close) - 1) * 100
    end

    def status(now)
      return :closed unless trading?(now) && in_session?

      at < now - Quote::LIVE_WITHIN ? :delayed : :live
    end

    # Delayed exchanges send their last prices after the close.
    def trading?(now) = now.between?(opens_at, closes_at + Quote::LONGEST_DELAY)

    # The last price of the session, which asking again can't change.
    def settled? = fetched_at > closes_at + Quote::LONGEST_DELAY

    # Nil while the price can change. Before an opening, the source gives the last one with the coming session's hours.
    def closed_at
      return closes_at if settled?

      at if fetched_at < opens_at
    end

    # Too early for a line, all the more so on a delayed exchange.
    def just_opened?(now) = now.between?(opens_at, opens_at + Quote::SLOWEST_START)

    def stale?(now) = fetched_at < now - (trading?(now) ? Quote::FRESH_FOR : Quote::CLOSED_FRESH_FOR)
  end

  Quote::LIVE_WITHIN = 2.minutes
  Quote::LONGEST_DELAY = 30.minutes
  Quote::SLOWEST_START = 45.minutes
  Quote::RANGE_LATE_BY = 10.minutes
  Quote::FRESH_FOR = 10.seconds
  Quote::DRAWN_FOR = 5.minutes
  Quote::EXTENDED_FRESH_FOR = 50.seconds
  Quote::CLOSED_FRESH_FOR = 10.minutes
end
