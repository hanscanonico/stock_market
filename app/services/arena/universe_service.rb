# frozen_string_literal: true

module Arena
  # The tradeable asset universe for an agent: all categories except
  # interest_rate (a yield, not a holding), optionally narrowed to a single
  # category via the agent's config (e.g. goldbug → commodity). Requires at
  # least 2 price rows so indicators/returns are computable.
  class UniverseService
    include Callable

    TRADEABLE_CATEGORIES = (Asset::CATEGORIES - %w[interest_rate]).freeze

    def initialize(agent:)
      @agent = agent
    end

    def call
      scope = Asset.where(asset_values_count: 2..)
      scope = if category.present?
                scope.by_type(category)
              else
                scope.where(assetable_type: tradeable_types)
              end
      scope.to_a
    end

    private

    def category
      @agent.config["universe_category"] || @agent.config[:universe_category]
    end

    def tradeable_types
      TRADEABLE_CATEGORIES.map { |c| "Assets::#{c.classify}" }
    end
  end
end
