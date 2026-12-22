# frozen_string_literal: true

module WindowSums
  private

  # A running sum is exact on stored prices, but would drift on the floats of an Arena replay.
  def window_sums(values, period)
    return values.each_cons(period).map(&:sum) unless values.all?(BigDecimal)
    return [] if values.size < period

    sum = values.first(period).sum
    [sum] + values.drop(period).zip(values).map { |entering, leaving| sum += entering - leaving }
  end
end
