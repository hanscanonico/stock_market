# frozen_string_literal: true

module Arena
  # +depth+ beyond top_n lets callers see the hysteresis tolerance zone.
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
