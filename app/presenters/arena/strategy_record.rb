# frozen_string_literal: true

module Arena
  # How often each house strategy beat the S&P 500, over rounds of one length: those follow one another. It counts
  # rounds as the leaderboard does, so the two pages agree.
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
    def finished = tallies.sum(&:finished)
    def beaten = tallies.sum(&:beaten)
    def since = tallies.map(&:since).min

    private

    def tally(key, agents)
      Tally.new(strategy_key: key, agents: agents.select(&:active?),
                rounds: agents.flat_map { |agent| rounds.fetch(agent.id, []) })
    end

    def rounds
      @rounds ||= Round.status_settled.where(arena_agent_id: agents.map(&:id))
                       .where.not(return_pct: nil).where.not(benchmark_return_pct: nil)
                       .group_by(&:arena_agent_id)
    end

    def agents
      @agents ||= Agent.listed.where(user_id: nil, horizon: @horizon).to_a
    end
  end
end
