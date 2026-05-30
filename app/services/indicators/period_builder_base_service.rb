# frozen_string_literal: true

module Indicators
  class PeriodBuilderBaseService
    include Callable
    include ChartDatasetHelper

    FALLBACK_COLOR = "rgb(128, 128, 128)"

    def initialize(asset_values:, periods:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @periods       = periods
    end

    def call
      @periods.map do |period|
        raw   = calculator_class.call(asset_values: @asset_values, period: period, warmup_values: @warmup_values)
        data  = data_key ? raw[data_key] : raw
        color = colors.fetch(period, FALLBACK_COLOR)
        extra = pane ? { pane: pane } : {}
        build_dataset(label: "#{label_prefix} #{period}", data: data, border_color: color)
          .merge(borderWidth: 1.5, pointRadius: 0, **extra)
      end
    end

    private

    def calculator_class = raise NotImplementedError, "#{self.class} must implement #calculator_class"
    def colors           = raise NotImplementedError, "#{self.class} must implement #colors"
    def label_prefix     = raise NotImplementedError, "#{self.class} must implement #label_prefix"
    def pane             = nil
    # override when the calculator returns a hash; e.g. ATR returns { value:, ... }
    def data_key         = nil
  end
end
