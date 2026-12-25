# frozen_string_literal: true

module LiveQuotes
  # The change of an index over a period under way, at its current price or else at its last close.
  class PeriodSoFar
    # +change+ is that of the last close, in %, and +last_day+ the last that the period counts.
    def initialize(change:, last_day:, live:)
      @change = change
      @live = live
      @counted = live.day_in_progress.present? && live.date <= last_day
    end

    def change = @counted ? ((100 + @change) * @live.price.to_f / @live.asset.current_price) - 100 : @change
    def moving? = @counted && @live.moving?
    def date = @counted ? @live.date : @live.asset.current_price_date
  end
end
