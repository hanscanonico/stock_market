# frozen_string_literal: true

module Assistant
  class ListArenaAgents < Tool
    include StrategyTerms

    tool_name "list_arena_agents"
    title "Read the user's Arena agents"
    description "The user's own trading agents of the Alpha Arena: their rules, and what their fake money has become."
    takes
    annotations(**READS)

    def answer
      page = Arena::MyAgentsPage.build(user: user)
      { total: page.agents.size, limit: page.limit, money: "fake", as_of: as_of(page),
        agents: page.rows.map { |row| row_of(row) } }.compact
    end

    private

    def as_of(page) = page.live.known? ? page.live.newest_at.iso8601 : page.valued_on

    def row_of(row)
      agent = row[:agent]
      { agent: agent.name, **strategy_of(agent), public: agent.public?, round: agent.horizon,
        value_usd: rounded(row[:current_value]), return_percent: rounded(row[:current_return]),
        created_on: agent.created_at.to_date, page: address_of(:alpha_arena_agent_path, slug: agent.slug) }.compact
    end
  end
end
