# frozen_string_literal: true

module Arena
  class LeaderboardPage
    HORIZONS = Arena::Agent::HORIZONS
    MIN_SETTLED_ROUNDS = 5

    NO_RECORD = { settled_rounds: 0, beaten_rounds: 0, avg_return: nil, wins: 0 }.freeze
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

    def show_my_backtests? = @viewer.present? && @viewer.arena_backtests.exists?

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

    def averages?
      rows.any? { |row| row[:avg_return] }
    end

    def monkeys?
      return @monkeys if defined?(@monkeys)

      @monkeys = rows.any? { |row| row[:monkeys] }
    end

    # The columns after the return, which the S&P 500's row leaves blank: those every screen shows, then the others.
    def blank_columns = 1 + (monkeys? ? 1 : 0) + (finished_rounds? ? 1 : 0)

    def blank_wide_columns
      2 + (finished_rounds? ? 1 : 0) + (averages? ? 1 : 0)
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

      return_pct = benchmark_return if benchmark
      @benchmark_row = return_pct && BenchmarkRow.new(since: board_start, return_pct: return_pct)
    end

    # From the week on a board whose first round is still running.
    def last_result
      @last_result ||= FinishedRound.recent(selected_horizon, limit: 1).first ||
                       FinishedRound.recent(Arena::Agent::SHORTEST_HORIZON, limit: 1).first
    end

    def outage
      return @outage if defined?(@outage)

      @outage = (Outage.since(board_start) if board_start)
    end

    def picks = @picks ||= StrategyPicks.build

    def studies = Studies.pages

    # Of the shortest rounds, which are the most numerous and follow one another.
    def record = @record ||= StrategyRecord.build(Arena::Agent::SHORTEST_HORIZON)

    def ai_chart
      return @ai_chart if defined?(@ai_chart)

      @ai_chart = AiChart.build(horizon: selected_horizon, on: valued_on)
    end

    # The first day of the round under way.
    def board_start = @board_start ||= open_rounds.each_value.map(&:started_on).min

    # The day of the last turn, whose closes the charts end at.
    def valued_on
      @valued_on ||= standings_at_the_close.each_value.map(&:on).max
    end

    def live = @live ||= LiveStandings.new(open_rounds.values)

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
      @agents ||= Arena::Agent.active.listed.competing.where(horizon: selected_horizon).to_a
    end

    # Every per-agent column is loaded in a fixed number of queries; the leaderboard is public and its agent
    # count grows without bound.
    def open_rounds
      @open_rounds ||= Arena::Round.where(arena_agent_id: agents.map(&:id), status: "open").index_by(&:arena_agent_id)
    end

    def records
      @records ||= begin
        settled = Arena::Round.where(arena_agent_id: agents.map(&:id)).on_record.group(:arena_agent_id)
        averages = settled.having("COUNT(*) >= ?", MIN_SETTLED_ROUNDS).average(:return_pct)
        beaten = settled.beat_benchmark.count
        wins = settled.where(rank: 1).count
        settled.count.to_h do |id, count|
          [id, { settled_rounds: count, beaten_rounds: beaten.fetch(id, 0), avg_return: averages[id],
                 wins: wins.fetch(id, 0) }]
        end
      end
    end

    # { round_id => standing }
    def places
      @places ||= standings_at_the_close.merge(live.standings.slice(*standings_at_the_close.keys))
    end

    def standings_at_the_close
      @standings_at_the_close ||= Standing.of(open_rounds.values)
    end

    def benchmark_return
      return benchmark.return_to(live.benchmark_price, from: board_start) if live.known?

      benchmark.live_return_pct(from: board_start, to: valued_on)
    end

    def row_for(agent)
      round = open_rounds[agent.id]
      place = places[round&.id]
      current_return = place&.return_pct
      benchmark_return = place&.benchmark_return_pct(benchmark: benchmark)
      {
        agent: agent,
        strategy: Arena::StrategyRegistry.description_for(agent.strategy_key),
        current_return: current_return,
        edge: benchmark_return && (current_return - benchmark_return),
        monkeys: round&.monkey_place,
        joined_on: (round.started_on if round && round.started_on > board_start),
        fees_paid: round&.fees_paid,
        trades_count: round&.trades_count,
        **records.fetch(agent.id, NO_RECORD)
      }
    end

    def benchmark
      @benchmark ||= Benchmark.new(from: board_start, to: valued_on) if valued_on
    end
  end
end
