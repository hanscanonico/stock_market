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
end
