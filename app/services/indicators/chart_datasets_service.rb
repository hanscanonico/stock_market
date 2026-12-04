# frozen_string_literal: true

module Indicators
  class ChartDatasetsService
    include Callable
    include ChartDatasetHelper

    LINE_STYLE = { borderWidth: 1.5, pointRadius: 0 }.freeze

    def initialize(config:, asset_values:, warmup_values: [], periods: nil, params: {})
      @config = config
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
      @params = params
    end

    def call
      (@periods.nil? ? [nil] : @periods).flat_map do |period|
        series = @config.compute(asset_values: @asset_values, warmup_values: @warmup_values,
                                 period: period, params: @params)
        @config.datasets.map { |dataset| render(dataset, series.fetch(dataset.output), period) }
      end
    end

    private

    def render(dataset, data, period)
      label = period && @config.takes_period? ? "#{dataset.label} #{period}" : dataset.label
      return bar_dataset(dataset, label, data) if dataset.bars?

      color = dataset.color || @config.color_for(period)
      build_dataset(label: label, data: data, border_color: color).merge(LINE_STYLE, dataset.style)
    end

    def bar_dataset(dataset, label, data)
      { label: label, type: "bar", data: data, backgroundColor: dataset.bar_colors_for(data), borderWidth: 0 }
    end
  end
end
