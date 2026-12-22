# frozen_string_literal: true

module Indicators
  # A classic alert, shown at /stock-alerts with the stocks that would have set it off.
  AlertExample = Data.define(:key, :article, :params) do
    def condition = ScreenerCriteria.new(params)
  end

  # No 200-day average here: closes adjusted for dividends move those crossings to other days.
  AlertExample::ALL = [
    AlertExample.new(key: :rsi_oversold, article: "rsi-indicator",
                     params: { indicator_kind: "rsi", period: 14, output: "value",
                               comparator: "crosses_below", threshold: 30 }),
    AlertExample.new(key: :rsi_overbought, article: "rsi-indicator",
                     params: { indicator_kind: "rsi", period: 14, output: "value",
                               comparator: "crosses_above", threshold: 70 }),
    AlertExample.new(key: :macd_above_signal, article: "macd-indicator",
                     params: { indicator_kind: "macd", output: "macd", comparator: "crosses_above",
                               compare_kind: "macd", compare_output: "signal" }),
    AlertExample.new(key: :above_upper_band, article: "bollinger-bands",
                     params: { indicator_kind: "bollinger_bands", period: 20, output: "upper",
                               comparator: "crosses_below", compare_kind: "price", compare_output: "value" })
  ].freeze
end
