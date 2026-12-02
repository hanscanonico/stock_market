# frozen_string_literal: true

module Arena
  class LeaderboardPage
    HORIZONS = Arena::Agent::HORIZONS
    DEFAULT_HORIZON = "week"
    MIN_SETTLED_ROUNDS = 5
    BENCHMARK_STRATEGY = "market_baseline"

    def self.build(params:, viewer: nil, ability: Ability.new(viewer))
      new(params: params, viewer: viewer, ability: ability)
    end

    def initialize(params:, viewer:, ability:)
      @params = params
      @viewer = viewer
      @ability = ability
    end

    def can_create_agent?
      @ability.can?(:create, Arena::Agent)
    end

    def can_backtest?
      @ability.can?(:create, Arena::Backtest)
    end

    def show_my_agents?
      return false unless @viewer

      can_create_agent? || @viewer.arena_agents.exists?
    end

    def horizons
      HORIZONS
    end

    def selected_horizon
      horizon = @params[:horizon].presence
      HORIZONS.include?(horizon) ? horizon : DEFAULT_HORIZON
    end

    def min_settled_rounds
      MIN_SETTLED_ROUNDS
    end

    def slippage_range_bps
      Arena::FeeSchedule::SCHEDULE.values.map(&:slippage_bps).minmax
    end

    def benchmark_label
      Arena::StrategyRegistry.fetch(BENCHMARK_STRATEGY).label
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
                                     .group(:arena_agent_id).having("COUNT(*) >= ?", MIN_SETTLED_ROUNDS)
                                     .average(:return_pct)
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
        benchmark: agent.user_id.nil? && agent.strategy_key == BENCHMARK_STRATEGY,
        avg_return: @average_returns[agent.id]&.to_f&.round(2),
        fees_paid: round&.fees_paid,
        trades_count: round&.trades_count
      }
    end

    def portfolio_value(round)
      return nil if round.nil? || latest_date.nil?

      # Arena::DailyJob's snapshot avoids a per-position N+1; only a round opened today lacks one.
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
