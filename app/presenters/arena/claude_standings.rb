# frozen_string_literal: true

module Arena
  # The Claude models beside the agent that picks at random, in the round that the leaderboard opens on.
  class ClaudeStandings < LeaderboardPage
    KEYS = [*StrategyRegistry.claude_keys, ClaudePage::BASELINE].freeze

    def self.build = new(params: {}, viewer: nil, ability: nil)

    def shown? = models.any? && benchmark_row.present?
    def models = rows.select { |row| StrategyRegistry.claude_keys.include?(row[:agent].strategy_key) }

    # As the page writes the gaps, so that no model is counted ahead by 0.00 points.
    def ahead = models.count { |row| row[:edge]&.round(2)&.positive? }

    private

    def agents = super.select { |agent| agent.user_id.nil? && KEYS.include?(agent.strategy_key) }
  end
end
