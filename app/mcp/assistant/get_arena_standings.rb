# frozen_string_literal: true

module Assistant
  class GetArenaStandings < Tool
    include StrategyTerms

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
      { round: board.selected_horizon, money: "fake", as_of: as_of(board), sp500: sp500(board),
        agents_ranked: board.rows.size, note: note_beyond(MOST, board.rows.size),
        standings: board.rows.first(MOST).map { |row| row_of(row) },
        page: address_of(:alpha_arena_path, horizon: board.selected_horizon) }.compact
    end

    private

    def as_of(board) = board.live.known? ? board.live.newest_at.iso8601 : board.valued_on

    def sp500(board)
      benchmark = board.benchmark_row or return
      { since: benchmark.since, return_percent: rounded(benchmark.return_pct) }
    end

    def row_of(row)
      agent = row[:agent]
      { rank: row[:rank], agent: agent.name, strategy: helpers.strip_tags(row[:strategy]),
        return_percent: rounded(row[:current_return]), ahead_of_sp500_points: rounded(row[:edge]),
        joined_on: row[:joined_on], finished_rounds: row[:settled_rounds], beat_sp500_in: row[:beaten_rounds],
        page: address_of(:alpha_arena_agent_path, slug: agent.slug) }.compact
    end
  end
end
