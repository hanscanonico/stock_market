# frozen_string_literal: true

module Indicators
  class SeriesResolverService
    include Callable

    def initialize(asset_values:, kind:, warmup_values: [], period: nil, params: {}, output: "value")
      @asset_values  = asset_values
      @warmup_values = warmup_values
      @kind          = kind.to_s
      @period        = period
      @params        = params || {}
      @output        = output.to_s
    end

    def call
      return @asset_values.map(&:close) if @kind == "price"

      config = IndicatorConfig::REGISTRY[@kind.to_sym]
      raise ArgumentError, "Unknown indicator: #{@kind}" unless config

      config.compute(asset_values: @asset_values, warmup_values: @warmup_values, period: @period, params: @params)
            .fetch(@output.to_sym)
    end
  end
end
