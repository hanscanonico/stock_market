# frozen_string_literal: true

module WilderSmoothing
  def wilder_rma(values, period)
    Array.new(values.size).tap do |result|
      seed_index = period - 1
      next if seed_index >= values.size

      result[seed_index] = values[0..seed_index].sum / period.to_f

      ((seed_index + 1)...values.size).each do |i|
        result[i] = ((result[i - 1] * (period - 1)) + values[i]) / period.to_f
      end
    end
  end
end
