# frozen_string_literal: true

module LiveQuotes
  # The change of an index over a period under way, at its current price or else at its last close.
  class PeriodSoFar
    # Nil for no PeriodUnderWay, or for one whose first session has no price yet.
    def self.of(period, live)
      so_far = new(**period.to_h.except(:first_day), live: live) if period
      so_far if so_far && so_far.date >= period.first_day
    end

    # The period of the last close, or the next one during its first session.
    def self.newest_of(period, live)
      following = new(change: 0, as_of: period.as_of, last_day: live.date, live: live) if period && live.day_in_progress
      following && following.date > period.last_day ? following : of(period, live)
    end

    # Nil once the month is over: the tables have it from its last close on.
    def self.january_of(period, live)
      so_far = newest_of(period, live)
      so_far if so_far&.date&.month == 1 && !so_far.over?
    end

    # +change+, in %, is that of the close of +as_of+, and +last_day+ the last that the period counts.
    def initialize(change:, as_of:, last_day:, live:)
      @change = change
      @as_of = as_of
      @last_day = last_day
      @live = live
      @counted = live.ahead_of_closes? && live.date <= last_day && live.asset.current_price_date == as_of
    end

    def change = @counted ? ((100 + @change) * @live.price.to_f / @live.asset.current_price) - 100 : @change
    def moving? = @counted && @live.moving?
    def date = @counted ? @live.date : @as_of
    def over? = !@counted && ExchangeSession.last_close?(@as_of, @last_day)
  end
end
