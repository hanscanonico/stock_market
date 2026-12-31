# frozen_string_literal: true

# The decimals of a price or a value under one unit: four, or as many as four significant digits need, without a
# zero past the fourth. $0.003157, not $0.0032, and $0.0001, not $0.0001000. chart_figures.js does the same.
module SmallNumber
  DECIMALS = 4
  # Those of the prices that alerts keep.
  MOST_DECIMALS = 8

  # +scale+ sets the significant digits in place of the value.
  def self.decimals(value, scale: value)
    most = (DECIMALS - [scale.to_d.exponent, 0].min).clamp(DECIMALS, MOST_DECIMALS)
    value.to_d.round(most).scale.clamp(DECIMALS, most)
  end

  # Enough that a value never reads as sitting on the threshold it is past: 29.996, not 30.00.
  def self.decimals_beside(threshold, value)
    usual = value.zero? || value.abs >= 1 ? 2 : decimals(value)
    (usual..MOST_DECIMALS).find { |digits| value.round(digits) != threshold } || usual
  end

  # The fewest, from two, at which different values read differently.
  def self.decimals_apart(values)
    different = values.map(&:to_d).uniq
    (2..MOST_DECIMALS).find { |digits| different.map { |value| value.round(digits) }.uniq.size == different.size } || 2
  end
end
