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
        highest: close(@past.highest), lowest: close(@past.lowest), **swings,
        by_year: by("%Y", @past.years), by_month: by("%Y-%m", @past.months),
        no_prices_between: @past.holes.presence }.compact
    end

    private

    def change = { (@asset.rate? ? :change_points : :change_percent) => rounded(@past.change) }

    def close((date, close)) = { date: date, close: AssetFacts.figure(close) }

    def swings
      swings = @past.swings or return {}
      { change_percent_a_year: rounded(swings.yearly), best_day: day(swings.best_day), worst_day: day(swings.worst_day),
        largest_fall: fall(swings.largest_fall), volatility_percent: rounded(swings.volatility) }
    end

    def day(move) = ({ date: move.first, percent: rounded(move.last) } if move)

    # Without the end of the period, an assistant says that the price never came back.
    def fall(fall)
      return unless fall

      { percent: rounded(fall.change), from: fall.from, to: fall.to,
        back_on: fall.back_on || "not by #{@past.last.first}" }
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
