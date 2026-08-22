# frozen_string_literal: true

module Arena
  # Read-side view model for the Alpha Arena leaderboard. Ranks the agents of one
  # horizon by their current round's live unrealized return; exposes all-time
  # wins / average return / fees as secondary columns. No writes.
  class LeaderboardPage
    HORIZONS = Arena::Agent::HORIZONS

    def self.build(params:)
      new(params: params)
    end

    def initialize(params:)
      @params = params
    end

    def horizons
      HORIZONS
    end

    def selected_horizon
      horizon = @params[:horizon].presence
      HORIZONS.include?(horizon) ? horizon : HORIZONS.first
    end

    def rows
      @rows ||= build_rows
    end

    private

    def build_rows
      agents = Arena::Agent.active.listed.where(horizon: selected_horizon).to_a
      preload(agents.map(&:id))
      agents
        .map { |agent| row_for(agent) }
        .sort_by { |row| -(row[:current_return] || -Float::INFINITY) }
        .each_with_index { |row, index| row[:rank] = index + 1 }
    end

    # Every per-agent column is loaded here in a fixed number of queries; the
    # leaderboard is public and its agent count grows without bound.
    def preload(agent_ids)
      @open_rounds = Arena::Round.where(arena_agent_id: agent_ids, status: "open").index_by(&:arena_agent_id)
      @latest_snapshots = latest_snapshots_by_round
      @wins = Arena::Round.where(arena_agent_id: agent_ids, rank: 1).group(:arena_agent_id).count
      @average_returns = Arena::Round.where(arena_agent_id: agent_ids, status: "settled")
                                     .group(:arena_agent_id).average(:return_pct)
    end

    def latest_snapshots_by_round
      return {} if latest_date.nil?

      Arena::Snapshot
        .where(arena_round_id: @open_rounds.values.map(&:id), date: ..latest_date)
        .order(:arena_round_id, date: :desc)
        .group_by(&:arena_round_id)
        .transform_values(&:first)
    end

    def row_for(agent)
      round = @open_rounds[agent.id]
      value = portfolio_value(round)
      {
        agent: agent,
        label: Arena::StrategyRegistry.label_for(agent.strategy_key),
        current_value: value,
        current_return: return_pct(round, value),
        wins: @wins.fetch(agent.id, 0),
        avg_return: @average_returns[agent.id]&.to_f&.round(2),
        fees_paid: round&.fees_paid,
        trades_count: round&.trades_count
      }
    end

    def portfolio_value(round)
      return nil if round.nil? || latest_date.nil?

      # Reuse the daily snapshot written by Arena::DailyJob instead of marking
      # the whole basket to market live (a per-position N+1 on assets_values).
      # Fall back to a live valuation only for a round opened today, which has
      # no snapshot yet.
      snapshot = @latest_snapshots[round.id]
      snapshot&.total_value || Arena::ValuationService.call(round: round, on: latest_date)
    end

    def return_pct(round, value)
      return nil if value.nil? || round.starting_cash.to_d.zero?

      ((value - round.starting_cash) / round.starting_cash * 100).to_f.round(2)
    end

    def latest_date
      return @latest_date if defined?(@latest_date)

      @latest_date = Assets::Value.maximum(:date)
    end
  end
end
