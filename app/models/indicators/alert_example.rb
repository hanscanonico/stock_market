# frozen_string_literal: true

module Indicators
  # A classic alert, shown at /stock-alerts with the stocks that would have set it off.
  AlertExample = Data.define(:key, :article) do
    def params = ReadyAlert.fetch(key)
    def condition = ScreenerCriteria.new(params)
  end

  # No 200-day average here: closes adjusted for dividends move those crossings to other days.
  AlertExample::ALL = [
    AlertExample.new(key: :rsi_oversold, article: "rsi-indicator"),
    AlertExample.new(key: :rsi_overbought, article: "rsi-indicator"),
    AlertExample.new(key: :macd_above_signal, article: "macd-indicator"),
    AlertExample.new(key: :above_upper_band, article: "bollinger-bands")
  ].freeze
end
