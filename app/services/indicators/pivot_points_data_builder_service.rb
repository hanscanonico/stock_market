# frozen_string_literal: true

module Indicators
  class PivotPointsDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-pivot_points-* tokens in 00-design-tokens.css
    LEVEL_COLORS = {
      p: "rgb(107, 114, 128)",
      r1: "rgb(34, 197, 94)",
      r2: "rgb(16, 185, 129)",
      r3: "rgb(20, 184, 166)",
      s1: "rgb(239, 68, 68)",
      s2: "rgb(220, 38, 38)",
      s3: "rgb(185, 28, 28)"
    }.freeze

    LEVEL_LABELS = { p: "PP P", r1: "PP R1", r2: "PP R2", r3: "PP R3",
                     s1: "PP S1", s2: "PP S2", s3: "PP S3" }.freeze

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      pivots = PivotPointsCalculatorService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values
      )

      LEVEL_COLORS.map do |level, color|
        data    = pivots.map { |v| v&.dig(level) }
        dataset = build_dataset(label: LEVEL_LABELS[level], data: data, border_color: color)
        dataset.merge(borderWidth: 1, pointRadius: 0, borderDash: level == :p ? [] : [3, 3])
      end
    end
  end
end
