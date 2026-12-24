# frozen_string_literal: true

module Arena
  # How a run on one asset compares with the same trades on random dates (docs/adr/0028-random-dates.md): the share
  # of them that did worse, their middle result, and the two that nine in ten lie between.
  RandomDates = Data.define(:random_beaten_pct, :random_low_value, :random_median_value, :random_high_value) do
    def verdict
      if random_beaten_pct >= 95 then :rare
      elsif random_beaten_pct >= 50 then :common
      elsif random_beaten_pct > 5 then :behind
      else :poor
      end
    end
  end
end
