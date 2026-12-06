# frozen_string_literal: true

module Arena
  # The USD price of assets on a day, or why it can't be trusted. See docs/adr/0015-arena-quotes.md.
  class Quotes
    MAX_STALENESS_DAYS = 7 # keeps delisted assets with ancient closes untradeable
    MAX_DAILY_MOVE_RATIO = 10
    MIN_DAILY_MOVE_RATIO = 1 / MAX_DAILY_MOVE_RATIO.to_r

    # close and date are the bar valuation can use; a reason means trading must not use it.
    Quote = Data.define(:close, :date, :usd_close, :reason, :point) do
      def trusted? = reason.nil?
    end

    def initialize(market:, on:)
      @market = market
      @on = on
    end

    def for(assets)
      points = @market.execution_prices(assets.map(&:id), on: @on)
      rates = @market.usd_rates(assets.map(&:currency_or_usd).uniq, on: @on)
      assets.to_h { |asset| [asset.id, quote(points[asset.id], rates[asset.currency_or_usd])] }
    end

    private

    def quote(point, rate)
      if point.nil? || point.close.nil? || point.close.to_d.zero?
        return Quote.new(close: nil, date: nil, usd_close: nil, reason: "missing_price", point: point)
      end

      close, date, reason = usable_close(point)
      reason ||= "missing_fx_rate" if rate.nil?
      Quote.new(close: close, date: date, usd_close: rate && (close.to_d * rate.to_d), reason: reason, point: point)
    end

    def usable_close(point)
      close, date = plausible_close(point)
      reason = if point.date < @on - MAX_STALENESS_DAYS then "stale_price"
               elsif implausible?(point.close, point.prev_close) then "implausible_move"
               end
      [close, date, reason]
    end

    # A jump the newest bar undoes was the bad bar, so the newest close stands; otherwise the newest is the bad one.
    def plausible_close(point)
      if !implausible?(point.close, point.prev_close) || undoes_spike?(point)
        [point.close, point.date]
      else
        [point.prev_close, point.prev_date]
      end
    end

    def undoes_spike?(point)
      point.prev_prev_close.present? && !implausible?(point.close, point.prev_prev_close)
    end

    def implausible?(close, reference)
      return false if reference.blank? || reference.to_d <= 0

      !(close.to_d / reference.to_d).between?(MIN_DAILY_MOVE_RATIO, MAX_DAILY_MOVE_RATIO)
    end
  end
end
