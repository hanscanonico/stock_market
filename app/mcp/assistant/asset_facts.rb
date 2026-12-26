# frozen_string_literal: true

module Assistant
  # What an answer says of an asset, from its LiveQuotes::InstrumentPrice. Every figure has its date or time.
  class AssetFacts
    # What the value of an asset is counted in, if not in a currency.
    UNITS = { "interest_rate" => "percent", "index" => "points" }.freeze

    def self.unit(asset)
      UNITS.key?(asset.category) ? { unit: UNITS[asset.category] } : { currency: asset.currency_or_usd }
    end

    # Prices under a cent keep the digits that say something.
    def self.figure(value) = value&.to_f&.round(SmallNumber.decimals(value))

    def initialize(live, page:)
      @live = live
      @asset = live.asset
      @page = page
    end

    def brief
      { symbol: @asset.symbol, name: @asset.processed_name, category: @asset.category, **self.class.unit(@asset),
        price: self.class.figure(@live.price), price_is: price_is, as_of: as_of, **change(@live.change),
        no_longer_quoted: @asset.retired? || nil, page: @page }.compact
    end

    def full = { **brief, one_year_range: one_year_range, returns: returns }.compact

    private

    def price_is
      return "last daily close" unless @live.quoted?

      @live.moving? ? "during the session" : "close of the session"
    end

    def as_of = @live.quoted? ? @live.local_time.iso8601 : @live.date

    # A rate moves in points: from 4.98% to 5.01% is +0.03 point, not +0.6%.
    def change(value) = { (@asset.rate? ? :change_points : :change_percent) => value&.to_f&.round(2) }

    def one_year_range
      range = @live.year_range or return
      below = @asset.rate? ? { below_high_points: range.below_high } : { below_high_percent: range.percent_below_high }
      { low: self.class.figure(range.low), high: self.class.figure(range.high),
        **below.transform_values { |distance| distance.to_f.round(2) } }
    end

    def returns
      @live.returns_strip&.select { |cell| cell[:available] }&.map do |cell|
        { period: cell[:label], from: cell[:from], **change(@asset.rate? ? cell[:difference] : cell[:value]) }
      end
    end
  end
end
