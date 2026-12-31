# frozen_string_literal: true

module FamousPatterns
  class IndexPage
    SYMBOL = "^GSPC"
    VERDICTS = %i[gone weaker still_there].freeze

    # Bar lengths in percent of the longer one, before and since.
    Bars = Data.define(:before, :since)

    def self.build = new

    # For the line on each pattern's own page.
    def self.outcomes_on(page) = build.outcomes.select { |outcome| outcome.pattern.page == page }

    def last_date = result&.last_date
    def outcomes = result&.outcomes || []
    def daily = outcomes.reject(&:yearly)
    def yearly = outcomes.select(&:yearly)
    def pages = outcomes.filter_map { |outcome| outcome.pattern.page }.uniq

    def verdicts = VERDICTS.index_with { |verdict| outcomes.count { |outcome| outcome.verdict == verdict } }
    def stronger = outcomes.select { |outcome| outcome.share_left.to_i >= 100 }
    def beating_chance = outcomes.select(&:beats_chance?)

    def bars(outcome)
      since = outcome.share_left.to_i.clamp(0..)
      longest = [100, since].max
      Bars.new(before: 100 * 100 / longest, since: since * 100 / longest)
    end

    private

    def result
      return @result if defined?(@result)

      @result = Assets::FamousPatternsService.call(symbol: SYMBOL)
    end
  end
end
