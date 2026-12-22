# frozen_string_literal: true

module Screeners
  # A fixed condition anyone can read the matches of, at /screeners/:slug.
  ReadyScreen = Data.define(:slug, :key, :comparator, :threshold) do
    def self.find(slug) = self::ALL.find { |screen| screen.slug == slug }

    def to_param = slug

    def criteria = ScreenerCriteria.new(criteria_params)

    def criteria_params
      { indicator_kind: "rsi", period: 14, output: "value", comparator: comparator, threshold: threshold }
    end

    # Enough decimals that a match never reads as sitting on the threshold: 70.004, not 70.00.
    def precision_for(value) = (2..).find { |digits| value.round(digits) != threshold }

    # The matches furthest past the threshold come first.
    def sort(matches)
      matches.sort_by { |match| [comparator == "is_below" ? match.value : -match.value, match.symbol] }
    end
  end

  ReadyScreen::ALL = [
    ReadyScreen.new(slug: "oversold-stocks", key: :oversold, comparator: "is_below", threshold: 30),
    ReadyScreen.new(slug: "overbought-stocks", key: :overbought, comparator: "is_above", threshold: 70)
  ].freeze
end
