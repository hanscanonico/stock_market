# frozen_string_literal: true

module Arena
  # The Claude models beside the agent that picks at random, in the round that the leaderboard opens on. The board is
  # still read whole, so that both pages give the S&P 500 from the same day and the same prices.
  class ClaudeStandings < LeaderboardPage
    def self.build(horizon: nil) = new(params: { horizon: horizon }, viewer: nil, ability: nil)

    def shown? = models.any? && benchmark_row.present?
    def rows = super.select { |row| row[:edge] && compared?(row[:agent]) }
    def models = rows.select { |row| claude?(row[:agent]) }

    # As the page writes the gaps, so that no model is counted ahead by 0.00 points.
    def ahead = models.count { |row| row[:edge].round(2).positive? }

    private

    def claude?(agent) = StrategyRegistry.claude_keys.include?(agent.strategy_key)
    def compared?(agent) = agent.user_id.nil? && (claude?(agent) || agent.strategy_key == ClaudePage::BASELINE)
  end
end
