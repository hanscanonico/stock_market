# frozen_string_literal: true

module Indicators
  class ChartDatasetsService
    include Callable
    include ChartDatasetHelper

    FILES = %w[config/indicators.yml app/models/indicator_{config,dataset}.rb app/models/assets/price_type.rb
               app/services/{concerns,indicators}/*.rb]
            .flat_map { |files| Rails.root.glob(files).sort }.freeze
    # For the key of a cached chart: a deploy that changes how indicators are drawn draws them again.
    CODE = Digest::SHA256.hexdigest(FILES.map(&:read).join).freeze

    LINE_STYLE = { type: "line", borderWidth: 1.5, pointRadius: 0 }.freeze

    def initialize(config:, asset_values:, warmup_values: [], periods: nil, params: {})
      @config = config
      @asset_values = asset_values
      @warmup_values = warmup_values
      @periods = periods
      @params = params
    end

    def call
      (@periods.nil? ? [nil] : @periods).flat_map do |period|
        series = @config.compute(asset_values: previous_bar + @asset_values,
                                 warmup_values: @warmup_values.first(@warmup_values.size - previous_bar.size),
                                 period: period, params: @params)
        @config.datasets.map { |dataset| render(dataset, series.fetch(dataset.output), period) }
      end
    end

    private

    # Computed with the window, then dropped: a bar coloured by change is compared with the one before it.
    def previous_bar
      @previous_bar ||= @config.datasets.any?(&:compares_bars?) ? @warmup_values.last(1) : []
    end

    def render(dataset, data, period)
      label = period && @config.takes_period? ? "#{dataset.label} #{period}" : dataset.label
      return bar_dataset(dataset, label, data) if dataset.bars?

      color = dataset.color || @config.color_for(period)
      build_dataset(label: label, data: points(data), border_color: color).merge(LINE_STYLE, dataset.style)
    end

    def bar_dataset(dataset, label, data)
      { label: label, type: "bar", data: points(data),
        backgroundColor: in_window(dataset.bar_colors_for(data)), borderWidth: 0 }
    end

    # Unrounded, the download is half as large again. Shares worth a hundredth of a cent need 12 decimals.
    def points(series) = in_window(series).map { |value| value&.round(value.abs < 1 ? 12 : 6) }

    def in_window(series) = series.drop(previous_bar.size)
  end
end
