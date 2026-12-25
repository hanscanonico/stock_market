# frozen_string_literal: true

module Corrections
  # An index against its last high: at its current price, at a close that isn't stored yet, or at the last stored one.
  class Standing
    delegate :high, to: :@result
    delegate :entered_on, to: :fall

    def initialize(result, live)
      @result = result
      @live = live
      @counted = live.ahead_of_closes? && live.asset.current_price_date == result.last_date
    end

    def moving? = @counted && @live.moving?
    def date = @counted ? @live.date : @result.last_date
    # Rounded as shown, so that a price equal to the high isn't a hair away.
    def change = ((price / high.close.round(2)) - 1) * 100

    # With the session that has just ended, but not with one under way.
    def state
      return fall.over ? :over : :under_way if moving? || !turning?

      fall.over ? :started : :ended
    end

    # What a close at the current price would do.
    def next_turn
      return unless moving? && turning?

      fall.over ? :starts : :ends
    end

    def lowest
      return { date: fall.low_on, depth: fall.depth } if moving? || change >= fall.depth

      { date: date, depth: change }
    end

    private

    def fall = @result.corrections.last
    def price = (@counted ? @live.price : @result.last_close).to_f.round(2)

    def turning?
      return false unless @counted

      fall.over ? price <= @result.turn_at.round(2) : price >= @result.turn_at.round(2)
    end
  end
end
