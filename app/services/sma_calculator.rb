# frozen_string_literal: true

class SmaCalculator
  include Callable

  def initialize(asset_values:, period:)
    @asset_values = asset_values
    @period = period
  end

  def call
    closes = @asset_values.map(&:close)
    closes.each_with_index.map do |_, i|
      next nil if i < @period - 1

      window = closes[(i - @period + 1)..i]
      window.sum / @period.to_f
    end
  end
end
