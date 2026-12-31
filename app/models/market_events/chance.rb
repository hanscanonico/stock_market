# frozen_string_literal: true

module MarketEvents
  # How many groups of as many ordinary days, drawn at random, had a median change at least as far out as the cases',
  # on the same side (docs/adr/0045-what-happened-next.md).
  class Chance
    DRAWS = 1_000
    # Of the draws, on either side: 5% in all, called rare and never proof, as in docs/adr/0028-random-dates.md.
    RARE_SHARE = 2.5

    attr_reader :share

    # +changes+ are those after the cases, +ordinary+ those after every day that could have been one.
    def self.of(changes, ordinary, random:, median: Median.of(changes), ordinary_median: Median.of(ordinary))
      medians = Array.new(DRAWS) { Median.of(ordinary.sample(changes.size, random: random)) }
      new(median, ordinary_median, medians)
    end

    def initialize(median, ordinary_median, medians)
      @higher = median >= ordinary_median
      far_out = medians.count { |drawn| @higher ? drawn >= median : drawn <= median }
      @share = far_out * 100.0 / medians.size
    end

    def higher? = @higher
    def rare? = share <= RARE_SHARE
  end
end
