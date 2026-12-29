# frozen_string_literal: true

module Arena
  module LevelWithHolding
    LEVEL = 0.995..1.005 # what one made for each dollar of the other, in a year

    def self.compare(value, held, days:)
      years = days / 365.25
      ratio = value.fdiv(held)
      return :level if ratio.between?(LEVEL.begin**years, LEVEL.end**years)

      ratio > 1 ? :ahead : :behind
    end

    def level_with_holding?
      benchmark_value.present? &&
        LevelWithHolding.compare(final_value, benchmark_value, days: (ends_on - starts_on).to_i) == :level
    end
  end
end
