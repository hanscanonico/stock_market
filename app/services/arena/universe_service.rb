# frozen_string_literal: true

module Arena
  # Reads bars dated on or before as_of only, so a backtest's past day sees the universe of that day.
  class UniverseService
    include Callable

    # Yields and FX rates are not holdings; see docs/adr/0007-arena-excludes-fx-pairs.md.
    TRADEABLE_CATEGORIES = (Asset::CATEGORIES - %w[interest_rate foreign_exchange]).freeze

    # A bar inside the staleness window, and a second bar on or before as_of (OFFSET 1 skips the first).
    TRADEABLE_ON_SQL = <<~SQL.squish
      EXISTS (SELECT 1 FROM asset_values fresh
              WHERE fresh.asset_id = assets.id AND fresh.date BETWEEN :fresh_from AND :as_of)
      AND EXISTS (SELECT 1 FROM asset_values earlier
                  WHERE earlier.asset_id = assets.id AND earlier.date <= :as_of OFFSET 1)
    SQL

    # Every asset the agent may ever trade; .call narrows it to as_of, Arena::Replay::Market with .tradeable?.
    def self.candidates(agent)
      category = agent.config["universe_category"] || agent.config[:universe_category]
      scope = Asset.where(asset_values_count: 2..) # cheap counter-cache bound on the two-bar rule
                   .where.not(symbol: Asset.symbols_with_fate)
      scope = category.present? ? scope.by_type(category) : scope.where(assetable_type: tradeable_types)
      scope.order(:id)
    end

    # The in-memory reading of #call.
    def self.tradeable?(asset, bars_on_or_before:, last_date:, as_of:)
      bars_on_or_before >= 2 && last_date >= as_of - Quotes::MAX_STALENESS_DAYS &&
        !AssetTakeover.closed(asset.symbol, on: as_of)
    end

    def self.tradeable_types
      TRADEABLE_CATEGORIES.map { |c| "Assets::#{c.classify}" }
    end
    private_class_method :tradeable_types

    def initialize(agent:, as_of:)
      @agent = agent
      @as_of = as_of
    end

    def call
      self.class.candidates(@agent)
          .where(TRADEABLE_ON_SQL, fresh_from: @as_of - Quotes::MAX_STALENESS_DAYS, as_of: @as_of)
          .where.not(symbol: AssetTakeover.symbols_closed_by(@as_of)).to_a
    end
  end
end
