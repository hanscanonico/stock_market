# frozen_string_literal: true

module Arena
  # Ranks an agent's universe as of a date and returns its top-N picks. +depth+
  # overrides how many best-first picks to return (defaults to the strategy's
  # top_n) so callers can also see the tolerance zone just beyond top_n.
  class ScoringService
    include Callable

    def initialize(agent:, as_of:, universe: nil, depth: nil)
      @agent = agent
      @as_of = as_of
      @universe = universe
      @depth = depth
    end

    def call
      universe = @universe || UniverseService.call(agent: @agent, as_of: @as_of)
      values_by_asset = RecentWindowService.call(assets: universe, as_of: @as_of)
      @agent.strategy.score(values_by_asset, @as_of).first(@depth || @agent.strategy.top_n)
    end
  end
end
