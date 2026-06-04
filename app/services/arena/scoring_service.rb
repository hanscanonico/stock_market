# frozen_string_literal: true

module Arena
  # Ranks an agent's universe as of a date and returns its top-N picks.
  class ScoringService
    include Callable

    def initialize(agent:, as_of:, universe: nil)
      @agent = agent
      @as_of = as_of
      @universe = universe
    end

    def call
      universe = @universe || UniverseService.call(agent: @agent)
      values_by_asset = RecentWindowService.call(assets: universe, as_of: @as_of)
      @agent.strategy.score(values_by_asset, @as_of).first(@agent.strategy.top_n)
    end
  end
end
