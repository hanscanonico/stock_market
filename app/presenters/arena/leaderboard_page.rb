# frozen_string_literal: true

module Arena
  class LeaderboardPage
    HORIZONS = Arena::Agent::HORIZONS
    MIN_SETTLED_ROUNDS = 5

    NO_RECORD = { settled_rounds: 0, beaten_rounds: 0, avg_return: nil }.freeze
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

    def show_my_agents?
      return false unless @viewer

      can_create_agent? || @viewer.arena_agents.exists?
    end

    def horizons
      HORIZONS
    end

    def selected_horizon
      @selected_horizon ||= HORIZONS.find { |horizon| horizon == @params[:horizon] } || opening_horizon
    end

    # Before a horizon's first round has finished, its columns about finished rounds would all be empty.
    def finished_rounds?
      rows.any? { |row| row[:settled_rounds].positive? }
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

      ahead = rows.take_while { |row| row[:edge]&.positive? }
      [*ahead, benchmark_row, *rows.drop(ahead.size)]
    end

    # Buy-and-hold since the board's oldest open round. An agent that joined later is compared from its own start.
    def benchmark_row
      return @benchmark_row if defined?(@benchmark_row)

      return_pct = benchmark&.live_return_pct(from: board_start, to: latest_date)
      @benchmark_row = return_pct && BenchmarkRow.new(since: board_start, return_pct: return_pct)
    end

    # From the week on a board whose first round is still running.
    def last_result
      @last_result ||= FinishedRound.recent(selected_horizon, limit: 1).first ||
                       FinishedRound.recent(Arena::Agent::SHORTEST_HORIZON, limit: 1).first
    end

    # Within the board's oldest open round.
    def outage
      return @outage if defined?(@outage)

      round = open_rounds.each_value.min_by(&:started_on)
      @outage = (Outage.longest_in(round.snapshots.order(:date).pluck(:date)) if round)
    end

    def picks = @picks ||= StrategyPicks.build

    def ai_chart
      return @ai_chart if defined?(@ai_chart)

      @ai_chart = AiChart.build(horizon: selected_horizon, on: latest_date)
    end

    private

    # Of the horizons with a finished round, the one under way for longest: a round that has just begun shows little
    # but the cost of its first trades.
    def opening_horizon
      finished = FinishedRound.ranked(HORIZONS).select(:horizon)
      starts = Arena::Round.status_open.where(horizon: finished).joins(:agent).merge(Arena::Agent.active.listed)
                           .group(:horizon).minimum(:started_on)
      starts.min_by { |horizon, started_on| [started_on, -HORIZONS.index(horizon)] }&.first || Arena::Agent::SHORTEST_HORIZON
    end

    # By the gap to the S&P 500 over each agent's own days, so one that joined late is ranked on equal terms.
    def build_rows
      agents
        .map { |agent| row_for(agent) }
        .sort_by { |row| -(row[:edge] || row[:current_return] || -Float::INFINITY) }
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
          [id, { settled_rounds: count, beaten_rounds: beaten.fetch(id, 0), avg_return: averages[id] }]
        end
      end
    end

    # { round_id => value }
    def latest_values
      @latest_values ||=
        Arena::Snapshot.where(arena_round_id: open_rounds.values.map(&:id), date: ..latest_date)
                       .order(:arena_round_id, date: :desc)
                       .pluck(Arel.sql("DISTINCT ON (arena_round_id) arena_round_id, total_value")).to_h
    end

    def row_for(agent)
      round = open_rounds[agent.id]
      current_return = round&.return_pct_at(portfolio_value(round))
      benchmark_return = round.benchmark_return_pct_on(latest_date, benchmark: benchmark) if current_return
      {
        agent: agent,
        strategy: Arena::StrategyRegistry.description_for(agent.strategy_key),
        current_return: current_return,
        edge: benchmark_return && (current_return - benchmark_return),
        joined_on: (round.started_on if round && round.started_on > board_start),
        wins: wins.fetch(agent.id, 0),
        fees_paid: round&.fees_paid,
        trades_count: round&.trades_count,
        **records.fetch(agent.id, NO_RECORD)
      }
    end

    def portfolio_value(round)
      return nil if latest_date.nil?

      # Arena::DailyJob's snapshot avoids a per-position N+1; only a round opened today lacks one.
      latest_values[round.id] || Arena::ValuationService.call(round: round, on: latest_date)
    end

    def board_start
      @board_start ||= open_rounds.each_value.map(&:started_on).min
    end

    def benchmark
      @benchmark ||= Benchmark.new(from: board_start, to: latest_date) if board_start && latest_date
    end

    def latest_date
      return @latest_date if defined?(@latest_date)

      @latest_date = Asset.newest_price_date
    end
  end
end
