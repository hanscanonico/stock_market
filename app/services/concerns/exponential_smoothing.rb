# frozen_string_literal: true

module ExponentialSmoothing
  private

  # Skips the leading blanks of an already smoothed series. A later one, from PPO over a zero average, counts as 0.0.
  def ema(values, period)
    start = values.index { |value| !value.nil? }
    return Array.new(values.size) if start.nil?

    Array.new(start) + smoothed(values.drop(start).map(&:to_f), period)
  end

  def smoothed(values, period)
    result = Array.new(values.size)
    return result if values.size < period

    weight = 2.0 / (period + 1)
    result[period - 1] = values[0, period].sum / period.to_f
    (period...values.size).each { |i| result[i] = (values[i] * weight) + (result[i - 1] * (1 - weight)) }
    result
  end
end
