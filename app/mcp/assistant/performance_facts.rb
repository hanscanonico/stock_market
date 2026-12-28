# frozen_string_literal: true

module Assistant
  # What an answer says of an asset over a past period, from an Assets::PastPerformanceService::Result.
  class PerformanceFacts
    include Formatting

    def initialize(asset, past)
      @asset = asset
      @past = past
    end

    def to_h
      { dividends: AssetFacts.dividends(@asset), from: close(@past.first), to: close(@past.last), **change,
        change_percent_a_year: rounded(@past.yearly), highest: close(@past.highest), lowest: close(@past.lowest),
        largest_fall: largest_fall, volatility_percent: rounded(@past.volatility),
        by_year: by("%Y", @past.years), by_month: by("%Y-%m", @past.months),
        no_prices_between: @past.holes.presence }.compact
    end

    private

    def change = { (@asset.rate? ? :change_points : :change_percent) => rounded(@past.change) }

    def close((date, close)) = { date: date, close: AssetFacts.figure(close) }

    def largest_fall
      fall = @past.largest_fall or return
      { percent: rounded(fall.change), from: fall.from, to: fall.to, back_on: fall.back_on }.compact
    end

    # {"2025": 17.88, "2026 up to 2026-12-24": 12.31}
    def by(format, spans)
      spans.to_h do |span|
        name = span.first_day.strftime(format)
        [span.up_to ? "#{name} up to #{span.up_to}" : name, rounded(span.change)]
      end.presence
    end
  end
end
