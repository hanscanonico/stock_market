# frozen_string_literal: true

module Indicators
  class HeikinAshiCalculatorService
    include Callable
    include NamedSeries

    OUTPUTS = %i[ha_open ha_high ha_low ha_close].freeze

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      series_from_rows(ha_rows, OUTPUTS)
    end

    private

    def ha_rows
      all_values = @warmup_values + @asset_values
      return Array.new(@asset_values.size) if all_values.empty?

      ha_series = compute_ha(all_values)
      offset    = @warmup_values.length
      ha_series[offset..]
    end

    def compute_ha(values)
      ha = Array.new(values.size)
      values.each_with_index { |bar, i| ha[i] = compute_ha_bar(bar, ha[i - 1], i) }
      ha
    end

    def compute_ha_bar(bar, prev_ha, index)
      o = bar.open.to_f
      h = bar.high.to_f
      l = bar.low.to_f
      c = bar.close.to_f

      ha_close = (o + h + l + c) / 4.0
      ha_open  = index.zero? ? (o + c) / 2.0 : (prev_ha[:ha_open] + prev_ha[:ha_close]) / 2.0
      { ha_open: ha_open, ha_high: [h, ha_open, ha_close].max,
        ha_low: [l, ha_open, ha_close].min, ha_close: ha_close }
    end
  end
end
