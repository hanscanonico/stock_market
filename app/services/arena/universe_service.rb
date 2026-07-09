# frozen_string_literal: true

module Arena
  # The tradeable asset universe for an agent: all categories except
  # interest_rate (a yield, not a holding), optionally narrowed to a single
  # category via the agent's config (e.g. goldbug → commodity). Requires at
  # least 2 price rows so indicators/returns are computable, and a price no
  # staler than MAX_STALENESS_DAYS as of the given date so dead/delisted
  # assets with decade-old closes aren't tradeable.
  #
  # current_price_date is a cache column maintained by Assets::Value's
  # after_commit callback (see Asset#refresh_price_cache!); a future bulk
  # write path (e.g. insert_all) would bypass it and silently stale this filter.
  class UniverseService
    include Callable

    TRADEABLE_CATEGORIES = (Asset::CATEGORIES - %w[interest_rate]).freeze
    MAX_STALENESS_DAYS = 7

    def initialize(agent:, as_of:)
      @agent = agent
      @as_of = as_of
    end

    def call
      scope = Asset.where(asset_values_count: 2..).where(current_price_date: (@as_of - MAX_STALENESS_DAYS)..)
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
