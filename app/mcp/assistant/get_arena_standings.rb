# frozen_string_literal: true

module Assistant
  class GetArenaStandings < Tool
    include AgentFacts

    MOST = 50

    tool_name "get_arena_standings"
    title "Read the Alpha Arena standings"
    description "How the public trading agents of the Alpha Arena, which trade fake money, are doing in the rounds " \
                "under way, next to the S&P 500."
    takes({ round: { type: "string", enum: Arena::Agent::HORIZONS,
                     description: "How long the rounds last. The one under way for longest unless given." } })
    annotations(**READS)

    def answer(round: nil)
      board = Arena::LeaderboardPage.build(params: { horizon: round })
      { round: board.selected_horizon, money: "fake", as_of: valued_at(board), sp500: sp500(board),
        agents_ranked: board.rows.size, note: note_beyond(MOST, board.rows.size), monkeys: monkeys(board),
        standings: board.rows.first(MOST).map { |row| row_of(row) },
        page: address_of(:alpha_arena_path, horizon: board.selected_horizon) }.compact
    end

    private

    def sp500(board)
      benchmark = board.benchmark_row or return
      { since: benchmark.since, return_percent: rounded(benchmark.return_pct) }
    end

    def monkeys(board)
      return unless board.monkeys?

      notes = %w[arena.monkeys.as_of arena.monkeys.what].map { |key| I18n.t(key) }
      [*notes, helpers.arena_monkeys_by_luck(board.rows.size)].join(" ")
    end

    def row_of(row)
      agent = row[:agent]
      { rank: row[:rank], id: agent.slug, agent: agent.name, strategy: row[:strategy],
        return_percent: rounded(row[:current_return]), ahead_of_sp500_points: rounded(row[:edge]),
        against_monkeys: helpers.arena_monkeys(row[:monkeys]),
        joined_on: row[:joined_on], finished_rounds: row[:settled_rounds], beat_sp500_in: row[:beaten_rounds],
        page: page_of(agent) }.compact
    end
  end
end
