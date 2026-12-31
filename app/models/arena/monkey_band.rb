# frozen_string_literal: true

module Arena
  # The 5%, 50% and 95% lines of 1,000 monkeys on each day of the rounds that start and end together
  # (docs/adr/0046-arena-monkeys.md). A closed band never changes again.
  class MonkeyBand < ApplicationRecord
    validates :horizon, :started_on, :ends_on, presence: true

    scope :closed, -> { where.not(closed_on: nil) }

    def self.of(round) = find_by(horizon: round.horizon, started_on: round.started_on, ends_on: round.ends_on)

    def closed? = closed_on?

    # The 5%, 50% and 95% lines over +dates+, nil on a day without them.
    def series(dates)
      dates.map { |date| lines[date.iso8601] || [nil, nil, nil] }.transpose
    end
  end
end
