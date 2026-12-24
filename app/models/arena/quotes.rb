# frozen_string_literal: true

module Arena
  # The USD price of assets on a day, or why it can't be trusted. See docs/adr/0015-arena-quotes.md.
  class Quotes
    MAX_STALENESS_DAYS = 7 # keeps delisted assets with ancient closes untradeable
    MAX_DAILY_MOVE_RATIO = 10
    MIN_DAILY_MOVE_RATIO = 1 / MAX_DAILY_MOVE_RATIO.to_r
    SHARE_CATEGORIES = %w[stock etf].freeze # a future gets a settlement price even on a day nobody trades it

    # close and date are the bar valuation can use; a reason means trading must not use it, except that a
    # sell may fill at a frozen bar's close (docs/adr/0017-stale-holdings-exit.md).
    Quote = Data.define(:close, :date, :usd_close, :reason, :point) do
      def trusted? = reason.nil?
      def priced_on?(day) = point&.date == day
      def weekdays_missed(day) = point ? (point.date.tomorrow..day).count(&:on_weekday?) : 0
      def tradeable?(side) = trusted? || (side == "sell" && reason == "frozen_price")
    end

    # A new price with nothing traded, on a share that traded the day before: nobody could buy or sell at it.
    def self.untraded_move?(asset, point)
      SHARE_CATEGORIES.include?(asset.category) && point.prev_close.present? && point.prev_volume.to_i.positive? &&
        point.volume.to_i.zero? && point.close.to_d != point.prev_close.to_d &&
        !implausible?(point.close, point.prev_close)
    end

    def self.implausible?(close, reference)
      return false if reference.blank? || reference.to_d <= 0

      !(close.to_d / reference.to_d).between?(MIN_DAILY_MOVE_RATIO, MAX_DAILY_MOVE_RATIO)
    end

    # Whether a bar, judged by the one before it, is a price someone could have traded at.
    def self.believable?(asset, bar, prior)
      point = ExecutionPricesService::PricePoint.new(close: bar.close, volume: bar.volume,
                                                     prev_close: prior&.close, prev_volume: prior&.volume)
      !untraded_move?(asset, point) && !implausible?(bar.close, prior&.close)
    end

    # The close valuation reads for the newest bar of +point+, and the date of the bar it comes from.
    def self.valued_close(asset, point)
      untraded_move?(asset, point) ? [point.prev_close, point.prev_date] : plausible_close(point)
    end

    # A jump the newest bar undoes was the bad bar, so the newest close stands; otherwise the newest is the bad one.
    def self.plausible_close(point)
      if !implausible?(point.close, point.prev_close) || undoes_spike?(point)
        [point.close, point.date]
      else
        [point.prev_close, point.prev_date]
      end
    end

    def self.undoes_spike?(point)
      point.prev_prev_close.present? && !implausible?(point.close, point.prev_prev_close)
    end
    private_class_method :plausible_close, :undoes_spike?

    def initialize(market:, on:)
      @market = market
      @on = on
    end

    def for(assets)
      points = @market.execution_prices(assets.map(&:id), on: @on)
      rates = @market.usd_rates(assets.map(&:currency_or_usd).uniq, on: @on)
      assets.to_h do |asset|
        point = points[asset.id]
        rate = rates[asset.currency_or_usd]
        takeover = AssetTakeover.closed(asset.symbol, on: @on)
        [asset.id, takeover ? payout(takeover, point, rate) : quote(asset, point, rate)]
      end
    end

    private

    def payout(takeover, point, rate)
      cash = takeover.cash_per_share
      Quote.new(close: cash, date: takeover.closed_on, usd_close: rate && (cash * rate.to_d),
                reason: ("missing_fx_rate" if rate.nil?), point: point)
    end

    def quote(asset, point, rate)
      if point.nil? || point.close.nil? || point.close.to_d.zero?
        return Quote.new(close: nil, date: nil, usd_close: nil, reason: "missing_price", point: point)
      end

      close, date = self.class.valued_close(asset, point)
      reason = refusal(point, untraded: self.class.untraded_move?(asset, point))
      reason ||= "missing_fx_rate" if rate.nil?
      Quote.new(close: close, date: date, usd_close: rate && (close.to_d * rate.to_d), reason: reason, point: point)
    end

    def refusal(point, untraded:)
      if point.date < @on - MAX_STALENESS_DAYS then "stale_price"
      elsif untraded then "untraded_move"
      elsif self.class.implausible?(point.close, point.prev_close) then "implausible_move"
      elsif frozen?(point) then "frozen_price"
      end
    end

    # The previous session repeated, or a close with nothing traded: what Yahoo serves for a halted or delisted stock.
    def frozen?(point)
      volume = point.volume.to_i
      point.prev_close.present? && point.close.to_d == point.prev_close.to_d &&
        (volume.zero? || volume == point.prev_volume.to_i)
    end
  end
end
