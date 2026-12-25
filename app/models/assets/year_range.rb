# frozen_string_literal: true

module Assets
  # The lowest and highest close of the year up to an asset's last bar, and where its last close stands, or a
  # newer price.
  class YearRange
    LOOKBACK_DAYS = 365
    # A newcomer's first weeks would all be "one-year" highs or lows.
    MIN_HISTORY_DAYS = 350
    # The pages write four decimals: below a cent, both ends would often read the same.
    MIN_CLOSE = 0.01

    attr_reader :low, :high, :close

    def self.for(asset, price: nil)
      last_date = asset.current_price_date
      return if last_date.nil? || last_date < Asset.stale_cutoff

      bar = Value.arel_table
      first_date, low, high = asset.asset_values.where(date: (last_date - LOOKBACK_DAYS)..last_date)
                                   .pick(bar[:date].minimum, bar[:close].minimum, bar[:close].maximum)
      return if first_date.nil? || first_date > last_date - MIN_HISTORY_DAYS || low < MIN_CLOSE

      new(low: low, high: high, close: price || asset.current_price)
    end

    def initialize(low:, high:, close:)
      @low = low
      @high = high
      @close = close
    end

    # A newer price can pass both ends, which are closes.
    def position
      return :above_high if close > high
      return :below_low if close < low
      return :at_high if close == high

      close == low ? :at_low : :between
    end

    def below_high = high - close
    def percent_below_high = below_high / high * 100
  end
end
