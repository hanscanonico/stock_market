# frozen_string_literal: true

module Arena
  # Reads bars dated on or before as_of only, so a backtest's past day sees the universe of that day.
  class UniverseService
    include Callable

    # Yields and FX rates are not holdings; see docs/adr/0007-arena-excludes-fx-pairs.md.
    TRADEABLE_CATEGORIES = (Asset::CATEGORIES - %w[interest_rate foreign_exchange]).freeze
    MAX_STALENESS_DAYS = 7 # keeps delisted assets with ancient closes untradeable

    # A bar inside the staleness window, and a second bar on or before as_of (OFFSET 1 skips the first).
    TRADEABLE_ON_SQL = <<~SQL.squish
      EXISTS (SELECT 1 FROM asset_values fresh
              WHERE fresh.asset_id = assets.id AND fresh.date BETWEEN :fresh_from AND :as_of)
      AND EXISTS (SELECT 1 FROM asset_values earlier
                  WHERE earlier.asset_id = assets.id AND earlier.date <= :as_of OFFSET 1)
    SQL

    def initialize(agent:, as_of:)
      @agent = agent
      @as_of = as_of
    end

    def call
      scope = Asset.where(asset_values_count: 2..) # cheap counter-cache pre-filter before the EXISTS probes
                   .where(TRADEABLE_ON_SQL, fresh_from: @as_of - MAX_STALENESS_DAYS, as_of: @as_of)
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
