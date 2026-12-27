# frozen_string_literal: true

module Arena
  # Daily USD-normalized total value of a round's basket, for equity curves.
  class Snapshot < ApplicationRecord
    belongs_to :round, class_name: "Arena::Round", foreign_key: :arena_round_id, inverse_of: :snapshots

    validates :date, :total_value, presence: true

    def self.last_settlement_date
      joins(:round).merge(Round.status_settled).maximum(:date)
    end

    # The last day that a daily run traded, with every close of that day in. A member's new agent can start on the day
    # after, while its closes still come in.
    def self.last_run_on
      joins(round: :agent).where(arena_agents: { strategy_key: StrategyRegistry.claude_keys }).maximum(:date)
    end

    # Written daily even on a closed market, so a repeated value means the agent's page did not change.
    def self.last_change_dates(agent_ids)
      with_previous_value = joins(:round).where(arena_rounds: { arena_agent_id: agent_ids }).select(<<~SQL.squish)
        arena_rounds.arena_agent_id, arena_snapshots.date, arena_snapshots.total_value,
        LAG(arena_snapshots.total_value) OVER (PARTITION BY arena_snapshots.arena_round_id ORDER BY arena_snapshots.date)
          AS previous_value
      SQL

      unscoped.from(with_previous_value, :snapshots)
              .where("snapshots.previous_value IS DISTINCT FROM snapshots.total_value")
              .group("snapshots.arena_agent_id")
              .maximum("snapshots.date")
    end
  end
end
