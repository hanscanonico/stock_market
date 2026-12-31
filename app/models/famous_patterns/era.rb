# frozen_string_literal: true

module FamousPatterns
  # The changes on a pattern's days or in its years, and in all the others, over a span of years.
  # +spread+ is the standard deviation of all of them.
  Era = Data.define(:pattern, :others, :spread) do
    def extra = pattern.average - others.average
    # The standard error of the gap between two groups of that size drawn at random.
    def margin = spread * Math.sqrt((1.0 / pattern.total) + (1.0 / others.total))
    def total = pattern.total + others.total
    def rises = rises_of(pattern) + rises_of(others)
    # A yearly pattern is right when its years rose and the others did not.
    def right = rises_of(pattern) + others.total - rises_of(others)

    private

    def rises_of(summary) = summary.total.zero? ? 0 : (summary.rise_share * summary.total / 100).round
  end
end
