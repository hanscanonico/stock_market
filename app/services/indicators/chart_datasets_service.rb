# frozen_string_literal: true

module Indicators
  class ChartDatasetsService
    include Callable
    include ChartDatasetHelper

    LINE_STYLE = { borderWidth: 1.5, pointRadius: 0 }.freeze

    BAR_RULES = {
      "sign" => ->(data) { data.map { |value| value.nil? || value >= 0 } },
      "change" => lambda do |data|
        previous = nil
        data.map do |value|
          up = value.nil? || previous.nil? || value >= previous
          previous = value unless value.nil?
          up
        end
      end
    }.freeze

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
      colors = BAR_RULES.fetch(dataset.bars).call(data).map do |up|
        up ? dataset.bar_colors[:up] : dataset.bar_colors[:down]
      end
      { label: label, type: "bar", data: data, backgroundColor: colors, borderWidth: 0 }
    end
  end
end
