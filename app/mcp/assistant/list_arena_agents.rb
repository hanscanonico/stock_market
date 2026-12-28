# frozen_string_literal: true

module Assistant
  class ListArenaAgents < Tool
    include AgentFacts

    tool_name "list_arena_agents"
    title "Read the user's Arena agents"
    description "The user's own trading agents of the Alpha Arena: their rules, and what their fake money has become."
    takes
    annotations(**READS)

    def answer
      page = Arena::MyAgentsPage.build(user: user)
      { total: page.agents.size, running: page.running, limit: page.limit, as_of: valued_at(page),
        agents: page.rows.map { |row| row_of(row) } }.compact
    end

    private

    def row_of(row)
      { **facts_of_agent(row[:agent]), value_usd: rounded(row[:current_value]),
                                       return_percent: rounded(row[:current_return]) }.compact
    end
  end
end
