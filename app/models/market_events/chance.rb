# frozen_string_literal: true

module MarketEvents
  # How many groups of as many ordinary days, drawn at random, had a figure (the median change unless told otherwise) at
  # least as far out as the cases', on the same side (docs/adr/0045-what-happened-next.md).
  class Chance
    DRAWS = 1_000
    # Of the draws, on either side: 5% in all, called rare and never proof, as in docs/adr/0028-random-dates.md.
    RARE_SHARE = 2.5

    attr_reader :share

    # +changes+ are those after the cases, +ordinary+ those after every day that could have been one.
    def self.of(changes, ordinary, random:, measure: Median.method(:of), draws: DRAWS)
      drawn = Array.new(draws) { measure.call(ordinary.sample(changes.size, random: random)) }
      new(measure.call(changes), measure.call(ordinary), drawn)
    end

    def initialize(figure, ordinary_figure, drawn)
      @higher = figure >= ordinary_figure
      far_out = drawn.count { |value| @higher ? value >= figure : value <= figure }
      @share = far_out * 100.0 / drawn.size
    end

    def higher? = @higher
    def rare? = share <= RARE_SHARE
  end
end
