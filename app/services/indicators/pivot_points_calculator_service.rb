# frozen_string_literal: true

module Indicators
  class PivotPointsCalculatorService
    include Callable
    include NamedSeries

    OUTPUTS = %i[p r1 s1 r2 s2 r3 s3].freeze

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      series_from_rows(pivot_rows, OUTPUTS)
    end

    private

    def pivot_rows
      all_values = @warmup_values + @asset_values
      return Array.new(@asset_values.size) if all_values.size < 2

      offset = @warmup_values.length

      Array.new(@asset_values.size) do |i|
        prev = (i + offset).zero? ? nil : all_values[i + offset - 1]
        next nil if prev.nil?

        compute_pivots(prev)
      end
    end

    def compute_pivots(bar)
      h = bar.high.to_f
      l = bar.low.to_f
      c = bar.close.to_f

      p = (h + l + c) / 3.0
      {
        p: p,
        r1: (2 * p) - l,
        s1: (2 * p) - h,
        r2: p + (h - l),
        s2: p - (h - l),
        r3: h + (2 * (p - l)),
        s3: l - (2 * (h - p))
      }
    end
  end
end
