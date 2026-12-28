# frozen_string_literal: true

module Assistant
  module AgentFacts
    include StrategyTerms

    private

    def facts_of_agent(agent)
      { id: agent.slug, agent: agent.name, **strategy_of(agent), public: agent.public?, round: agent.horizon,
        money: "fake", created_on: agent.created_at.to_date, page: page_of(agent), **pause_of(agent) }
    end

    def pause_of(agent)
      return {} unless agent.paused?

      { paused_since: agent.paused_at.to_date,
        paused_because: ("the free plan runs #{Entitlement::FREE_ARENA_AGENTS}" if agent.user_id == user.id) }.compact
    end

    def page_of(agent) = address_of(:alpha_arena_agent_path, slug: agent.slug)

    # As ArenaHelper#arena_valued_on tells it on the site.
    def valued_at(page) = page.live.known? ? page.live.newest_at.iso8601 : page.valued_on
  end
end
