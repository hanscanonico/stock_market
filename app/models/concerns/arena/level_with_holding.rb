# frozen_string_literal: true

module Arena
  # For a stored test that ran beside simply holding.
  module LevelWithHolding
    LEVEL = 0.995..1.005 # what one made for each dollar of the other, in a year

    # Too close to call one better.
    def level_with_holding?
      years = (ends_on - starts_on).to_i / 365.25
      benchmark_value.present? && (final_value / benchmark_value).between?(LEVEL.begin**years, LEVEL.end**years)
    end
  end
end
