# frozen_string_literal: true

module Falls
  # An index against its last high: at its current price, at a close that isn't stored yet, or at the last stored one.
  class Standing
    delegate :high, to: :@result
    delegate :entered_on, to: :fall

    # +entry+ is the share of the high at which a fall counts: 0.9 for a fall of 10%.
    def initialize(result, live, entry:)
      @result = result
      @live = live
      @entry = entry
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

    # The close that would end the fall under way, or else start the next one.
    def turn_at
      case state
      when :over then peak.close * @entry
      when :ended then last_close * @entry
      when :started then end_after(last_close)
      when :under_way then end_after([low, last_close].min)
      end
    end

    # The high, or the close of a session that has just ended above it.
    def peak = moving? || price <= high.close ? high : high.with(date: date, close: price)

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

    def fall = @result.last_fall
    def price = (@counted ? @live.price : @result.last_close).to_f.round(2)
    def last_close = moving? ? @result.last_close : price
    def low = high.close * (1 + (fall.depth / 100))
    def end_after(low) = [low * FallsFromHighs::REBOUND, high.close].min

    def turning?
      return false unless @counted

      fall.over ? price <= (high.close * @entry).round(2) : price >= end_after(low).round(2)
    end
  end
end
