# frozen_string_literal: true

module Arena
  # How a run on one asset compares with the same trades on random dates (docs/adr/0028-random-dates.md): the share
  # of them that did worse, their middle result, and the two that nine in ten lie between.
  RandomDates = Data.define(:random_beaten_pct, :random_low_value, :random_median_value, :random_high_value) do
    def verdict
      if random_beaten_pct >= 95 then :rare
      elsif beat_most? then :common
      elsif random_beaten_pct > 5 then :behind
      else :poor
      end
    end

    def beat_most? = random_beaten_pct >= 50

    # That a strategy without skill beats as many random dates: its rank among them is even odds. Never below what the
    # share printed rounded down gives (arena_random_share), so that a reader redoing the sum finds no more.
    def chance_alone
      draws = RandomDatesService::DRAWS
      as_good = draws - (random_beaten_pct * draws / 100).round
      [(as_good + 1.0) / (draws + 1), 1 - (random_beaten_pct.floor / 100.0)].max
    end
  end
end
