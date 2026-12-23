# frozen_string_literal: true

module Arena
  # How often each house strategy beat the S&P 500, over rounds of one length: those follow one another.
  class StrategyRecord
    BASELINE = "random_monkey"
    MIN_ROUNDS = LeaderboardPage::MIN_SETTLED_ROUNDS

    delegate :any?, to: :tallies

    def self.build(horizon) = new(horizon)

    def initialize(horizon)
      @horizon = horizon
    end

    def tallies
      @tallies ||= agents.group_by(&:strategy_key)
                         .map { |key, agents| tally(key, agents) }
                         .select { |tally| tally.finished >= MIN_ROUNDS }
                         .sort_by { |tally| [-tally.beaten.fdiv(tally.finished), -tally.average_edge] }
    end

    def baseline = tallies.find { |tally| tally.strategy_key == BASELINE }
    def ahead = tallies.select { |tally| tally.beaten * 2 > tally.finished }
    def beaten_pct = tallies.sum(&:beaten) * 100.0 / tallies.sum(&:finished)
    def rounds_count = tallies.flat_map(&:rounds).uniq(&:ends_on).size
    def since = tallies.map(&:since).min

    private

    def tally(key, agents)
      Tally.new(strategy_key: key, agents: agents.select(&:active?),
                rounds: agents.flat_map { |agent| rounds.fetch(agent.id, []) })
    end

    def rounds
      @rounds ||= Round.where(arena_agent_id: agents.map(&:id)).on_record.group_by(&:arena_agent_id)
    end

    def agents
      @agents ||= Agent.listed.where(user_id: nil, horizon: @horizon).to_a
    end
  end
end
