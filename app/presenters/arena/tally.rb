# frozen_string_literal: true

module Arena
  # Finished rounds against the S&P 500. +agents+ are the ones still playing; the rounds of a retired one stay.
  Tally = Data.define(:strategy_key, :agents, :rounds) do
    def name = StrategyRegistry.label_for(strategy_key)
    def finished = rounds.size
    def beaten = rounds.count { |round| round.edge_pct.positive? }
    def wins = rounds.count { |round| round.rank == 1 }
    def average_edge = (rounds.sum(&:edge_pct) / finished if rounds.any?)
    def since = rounds.map(&:started_on).min

    # Over the rounds already set against their monkeys.
    def monkeys = MonkeyPlace.average(rounds.filter_map(&:monkey_place))
  end
end
