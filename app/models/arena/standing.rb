# frozen_string_literal: true

module Arena
  # Where an open round stood after its last turn. Each market's closes arrive in their own time, so a value
  # worked out between two daily runs would mix two days.
  Standing = Data.define(:round, :on, :value) do
    # { round id => standing }, in one query.
    def self.of(rounds)
      rounds = rounds.index_by(&:id)
      Snapshot.where(arena_round_id: rounds.keys).order(:arena_round_id, date: :desc)
              .pluck(Arel.sql("DISTINCT ON (arena_round_id) arena_round_id, date, total_value"))
              .to_h { |id, on, value| [id, new(round: rounds.fetch(id), on: on, value: value)] }
    end

    def return_pct = round.return_pct_at(value)

    # Pass +benchmark+ to share its closes between rounds.
    def benchmark_return_pct(**) = round.benchmark_return_pct_on(on, **)
  end
end
