# frozen_string_literal: true

module Indicators
  class BollingerBandsCalculatorService
    include Callable
    include NamedSeries
    include WindowSums

    MULTIPLIER = 2
    OUTPUTS = %i[middle upper lower].freeze

    def initialize(asset_values:, period:, warmup_values: [])
      @asset_values = asset_values
      @warmup_values = warmup_values
      @period = period
    end

    def call
      series_from_rows(band_rows, OUTPUTS)
    end

    private

    def band_rows
      closes = (@warmup_values + @asset_values).map(&:close)
      bands = means_and_variances(closes).map { |mean, variance| band(mean, Math.sqrt(variance)) }

      (Array.new(@period - 1) + bands).last(@asset_values.size)
    end

    def band(middle, stddev)
      { middle: middle, upper: middle + (MULTIPLIER * stddev), lower: middle - (MULTIPLIER * stddev) }
    end

    # Population variance (÷N), not sample (÷N-1) — standard for Bollinger Bands
    def means_and_variances(closes)
      return closes.each_cons(@period).map { |window| mean_and_variance(window) } unless closes.all?(BigDecimal)

      squares = window_sums(closes.map { |close| close * close }, @period)
      window_sums(closes, @period).zip(squares).map do |sum, sum_of_squares|
        [sum / @period.to_f, ((@period * sum_of_squares) - (sum * sum)) / (@period * @period).to_f]
      end
    end

    def mean_and_variance(window)
      mean = window.sum / @period.to_f
      [mean, window.sum { |close| (close - mean)**2 } / @period.to_f]
    end
  end
end
