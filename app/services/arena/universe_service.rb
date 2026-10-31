# frozen_string_literal: true

module Arena
  # current_price_date is maintained by an Assets::Value after_commit (Asset#refresh_price_cache!);
  # a bulk write path such as insert_all would bypass it and silently stale this filter.
  class UniverseService
    include Callable

    # Yields and FX rates are not holdings; see docs/adr/0007-arena-excludes-fx-pairs.md.
    TRADEABLE_CATEGORIES = (Asset::CATEGORIES - %w[interest_rate foreign_exchange]).freeze
    MAX_STALENESS_DAYS = 7 # keeps delisted assets with ancient closes untradeable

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
