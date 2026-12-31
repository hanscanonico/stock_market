# frozen_string_literal: true

module FamousPatterns
  # The changes on a pattern's days or in its years, and in all the others, over a span of years.
  # +spreads+ are the sample standard deviations of each group, pattern first.
  Era = Data.define(:pattern, :others, :spreads) do
    def extra = pattern.average - others.average

    # Welch's standard error of the gap, each group with its own spread. Nil while a group has a single change.
    def margin
      pattern_spread, others_spread = spreads
      Math.sqrt(((pattern_spread**2) / pattern.total) + ((others_spread**2) / others.total)) if spreads.all?
    end

    def total = pattern.total + others.total
    def rises = rises_of(pattern) + rises_of(others)
    # A yearly pattern is right when its years rose and the others did not.
    def right = rises_of(pattern) + others.total - rises_of(others)

    private

    def rises_of(summary) = summary.total.zero? ? 0 : (summary.rise_share * summary.total / 100).round
  end
end
