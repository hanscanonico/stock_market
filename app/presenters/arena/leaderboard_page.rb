# frozen_string_literal: true

module Arena
  class LeaderboardPage
    HORIZONS = Arena::Agent::HORIZONS
    DEFAULT_HORIZON = "week"
    MIN_SETTLED_ROUNDS = 5

    Record = Data.define(:settled, :beaten, :average_return)
    NO_RECORD = Record.new(settled: 0, beaten: 0, average_return: nil)
    BenchmarkRow = Data.define(:since, :return_pct)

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

    def rows
      @rows ||= build_rows
    end

    # The rows with the S&P 500 in its place among them, unranked.
    def standings
      return rows if benchmark_row.nil?

      ahead = rows.take_while { |row| row[:current_return] && row[:current_return] > benchmark_row.return_pct }
      [*ahead, benchmark_row, *rows.drop(ahead.size)]
    end

    # Buy-and-hold since the board's oldest open round. An agent that joined later is compared from its own start.
    def benchmark_row
      return @benchmark_row if defined?(@benchmark_row)

      since = open_rounds.each_value.map(&:started_on).min
      return_pct = benchmark_return(since) if since
      @benchmark_row = return_pct && BenchmarkRow.new(since: since, return_pct: return_pct)
    end

    def ai_chart
      return @ai_chart if defined?(@ai_chart)

      @ai_chart = AiChart.build(horizon: selected_horizon, on: latest_date)
    end

    private

    def build_rows
      agents
        .map { |agent| row_for(agent) }
        .sort_by { |row| -(row[:current_return] || -Float::INFINITY) }
        .each_with_index { |row, index| row[:rank] = index + 1 }
    end

    def agents
      @agents ||= Arena::Agent.active.listed.where(horizon: selected_horizon).to_a
    end

    # Every per-agent column is loaded in a fixed number of queries; the leaderboard is public and its agent
    # count grows without bound.
    def open_rounds
      @open_rounds ||= Arena::Round.where(arena_agent_id: agents.map(&:id), status: "open").index_by(&:arena_agent_id)
    end

    def wins
      @wins ||= Arena::Round.where(arena_agent_id: agents.map(&:id), rank: 1).group(:arena_agent_id).count
    end

    def records
      @records ||= begin
        settled = Arena::Round.status_settled.where(arena_agent_id: agents.map(&:id)).group(:arena_agent_id)
        averages = settled.having("COUNT(*) >= ?", MIN_SETTLED_ROUNDS).average(:return_pct)
        beaten = settled.beat_benchmark.count
        settled.count.to_h do |id, count|
          [id, Record.new(settled: count, beaten: beaten.fetch(id, 0), average_return: averages[id]&.to_f&.round(2))]
        end
      end
    end

    def latest_snapshots
      @latest_snapshots ||=
        if latest_date.nil?
          {}
        else
          Arena::Snapshot.where(arena_round_id: open_rounds.values.map(&:id), date: ..latest_date)
                         .order(:arena_round_id, date: :desc)
                         .group_by(&:arena_round_id)
                         .transform_values(&:first)
        end
    end

    def row_for(agent)
      round = open_rounds[agent.id]
      current_return = round&.return_pct_at(portfolio_value(round))
      benchmark_return = benchmark_return(round.started_on) if current_return
      record = records.fetch(agent.id, NO_RECORD)
      {
        agent: agent,
        strategy: I18n.t("arena.strategies.#{agent.strategy_key}"),
        current_return: current_return,
        edge: benchmark_return && (current_return - benchmark_return).round(2),
        wins: wins.fetch(agent.id, 0),
        settled_rounds: record.settled,
        beaten_rounds: record.beaten,
        avg_return: record.average_return,
        fees_paid: round&.fees_paid,
        trades_count: round&.trades_count
      }
    end

    def portfolio_value(round)
      return nil if latest_date.nil?

      # Arena::DailyJob's snapshot avoids a per-position N+1; only a round opened today lacks one.
      snapshot = latest_snapshots[round.id]
      snapshot&.total_value || Arena::ValuationService.call(round: round, on: latest_date)
    end

    def benchmark_return(since)
      return nil if latest_date.nil?

      @benchmark ||= Benchmark.new(from: open_rounds.each_value.map(&:started_on).min, to: latest_date)
      @benchmark.return_pct(from: since, to: latest_date)&.to_f&.round(2)
    end

    def latest_date
      return @latest_date if defined?(@latest_date)

      @latest_date = Assets::Value.maximum(:date)
    end
  end
end
