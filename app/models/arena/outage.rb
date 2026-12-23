# frozen_string_literal: true

module Arena
  # Days without the daily run: no agent could trade, so each one kept what it held.
  Outage = Data.define(:from, :to) do
    # +dates+ are the days a round was valued, oldest first. A shorter gap is a day dated off, not an outage.
    def self.longest_in(dates)
      last, back = dates.each_cons(2).max_by { |before, after| after - before }
      new(from: last + 1, to: back - 1) if last && back - last > FinishedRound::CLOSING_DAYS
    end

    def days = (to - from).to_i + 1
  end
end
