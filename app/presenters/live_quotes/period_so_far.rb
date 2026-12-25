# frozen_string_literal: true

module LiveQuotes
  # The change of an index over a period under way, at its current price or else at its last close.
  class PeriodSoFar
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
