# frozen_string_literal: true

module Screeners
  # A fixed condition anyone can read the matches of, at /screeners/:slug. +strategy+ is the ready-made one built on it.
  ReadyScreen = Data.define(:slug, :key, :strategy, :condition) do
    def self.find(slug) = self::ALL.find { |screen| screen.slug == slug }

    def to_param = slug

    def criteria = ScreenerCriteria.new(criteria_params)
    def criteria_params = { output: "value", **condition }

    def indicator = condition.fetch(:indicator_kind)
    def threshold = condition[:threshold]

    # The matches furthest past the threshold come first. Without one, they keep their order.
    def sort(matches)
      return matches unless threshold

      matches.sort_by { |match| [condition[:comparator] == "is_below" ? match.value : -match.value, match.symbol] }
    end
  end

  ReadyScreen::RSI = { indicator_kind: "rsi", period: 14 }.freeze
  # A price that rises above its average is an average that falls below the price.
  ReadyScreen::AVERAGE = { indicator_kind: "sma", period: 200, compare_kind: "price" }.freeze

  ReadyScreen::ALL = [
    ReadyScreen.new(slug: "oversold-stocks", key: :oversold, strategy: "rsi_30_70",
                    condition: { **ReadyScreen::RSI, comparator: "is_below", threshold: 30 }),
    ReadyScreen.new(slug: "overbought-stocks", key: :overbought, strategy: "rsi_30_70",
                    condition: { **ReadyScreen::RSI, comparator: "is_above", threshold: 70 }),
    ReadyScreen.new(slug: "stocks-crossing-above-200-day-moving-average", key: :above_average,
                    strategy: "200_day_average", condition: { **ReadyScreen::AVERAGE, comparator: "crosses_below" }),
    ReadyScreen.new(slug: "stocks-crossing-below-200-day-moving-average", key: :below_average,
                    strategy: "200_day_average", condition: { **ReadyScreen::AVERAGE, comparator: "crosses_above" })
  ].freeze
end
