# frozen_string_literal: true

module LiveQuotes
  # The change of an index over a period under way, at its current price or else at its last close.
  class PeriodSoFar
    # Nil for no PeriodUnderWay, or for one whose first session has no price yet.
    def self.of(period, live)
      so_far = new(**period.to_h.except(:first_day), live: live) if period
      so_far if so_far && so_far.date >= period.first_day
    end

    # The month of the last close, or the next one from its first session on.
    def self.month_of(period, live)
      if period && live.day_in_progress
        following = new(change: 0, as_of: period.as_of, last_day: live.date.end_of_month, live: live)
      end
      following && following.date > period.last_day ? following : of(period, live)
    end

    # Until February has a close, that of January is still the last one here.
    def self.january_of(period, live)
      so_far = period&.first_day&.month == 1 ? of(period, live) : month_of(period, live)
      so_far if so_far&.date&.month == 1
    end

    # +change+, in %, is that of the close of +as_of+, and +last_day+ the last that the period counts.
    def initialize(change:, as_of:, last_day:, live:)
      @change = change
      @as_of = as_of
      @live = live
      @counted = live.ahead_of_closes? && live.date <= last_day && live.asset.current_price_date == as_of
    end

    def change = @counted ? ((100 + @change) * @live.price.to_f / @live.asset.current_price) - 100 : @change
    def moving? = @counted && @live.moving?
    def date = @counted ? @live.date : @as_of
  end
end
