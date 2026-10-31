# frozen_string_literal: true

module Indicators
  # VWAP resets at the start of each visible window, so warmup values from before
  # that window are accepted (every indicator builder passes them) and discarded.
  class VwapCalculatorService
    include Callable

    def initialize(asset_values:, **)
      @asset_values = asset_values
    end

    def call
      { value: value_series }
    end

    private

    def value_series
      return [] if @asset_values.empty?

      cum_tpv = 0.0
      cum_vol = 0.0

      @asset_values.map do |v|
        tp  = (v.high.to_f + v.low.to_f + v.close.to_f) / 3.0
        vol = v.volume.to_f
        cum_tpv += tp * vol
        cum_vol += vol
        cum_vol.zero? ? nil : cum_tpv / cum_vol
      end
    end
  end
end
