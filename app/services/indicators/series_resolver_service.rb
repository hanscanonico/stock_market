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
      raise ArgumentError, "Unknown or non-alertable indicator: #{@kind}" unless config&.calculator

      result = invoke_calculator(config)
      extract_output(result)
    end

    private

    def invoke_calculator(config)
      accepted = config.calculator.instance_method(:initialize).parameters.map(&:last)
      kwargs   = { asset_values: @asset_values, warmup_values: @warmup_values }
      kwargs[:period] = @period if accepted.include?(:period) && @period
      kwargs[:params] = @params if accepted.include?(:params) && @params.present?
      config.calculator.call(**kwargs)
    end

    def extract_output(result)
      return extract_from_hash(result) if result.is_a?(Hash)
      return result unless result.is_a?(Array)

      extract_from_array(result)
    end

    def extract_from_hash(result)
      result[@output.to_sym] || result[@output]
    end

    def extract_from_array(result)
      first_non_nil = result.find { |v| !v.nil? }
      return result unless first_non_nil.is_a?(Hash)

      result.map { |v| v&.dig(@output.to_sym) || v&.dig(@output) }
    end
  end
end
