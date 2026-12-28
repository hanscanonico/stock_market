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

    def self.assets
      Asset.where(asset_values_count: 2..) # cheap counter-cache bound on the two-bar rule
           .where.not(symbol: Asset.symbols_with_fate)
           .where(assetable_type: TRADEABLE_CATEGORIES.map { |category| "Assets::#{category.classify}" })
    end

    # The Arena's day: the last one over everywhere (an Asian index closes hours before the daily run), whatever
    # weekend date some currency pairs carry.
    def self.newest_price_date
      assets.where(current_price_date: ...Date.current).newest_price_date
    end

    def self.shares_priced_on?(day)
      Assets::Value.exists?(date: day, asset_id: assets.by_type("stock").select(:id))
    end

    # Every asset the agent may ever trade, or that a strategy picks from without one; .call narrows it to as_of,
    # Arena::Replay::Market with .tradeable?.
    def self.candidates(agent)
      category = agent&.universe_category
      symbols = Array(agent&.universe_symbols)
      scope = category.present? ? assets.by_type(category) : assets
      if symbols.any?
        scope = scope.where(symbol: symbols)
      elsif !agent&.takes_picks?
        scope = scope.where.not(symbol: Asset.symbols_traded_by_name_only)
      end
      scope.order(:id)
    end

    # The in-memory reading of #call.
    def self.tradeable?(asset, bars_on_or_before:, last_date:, as_of:)
      bars_on_or_before >= 2 && last_date >= as_of - Quotes::MAX_STALENESS_DAYS &&
        !AssetTakeover.closed(asset.symbol, on: as_of)
    end

    # Whether others of its kind and currency have recent prices. An asset without any was then delisted: when its
    # whole market is silent, it's a holiday or an outage.
    def self.market_quotes?(asset, as_of:)
      new(as_of: as_of).tradeable.by_type(asset.category).exists?(currency: asset.currency)
    end

    def initialize(as_of:, agent: nil)
      @agent = agent
      @as_of = as_of
    end

    def call = tradeable.to_a

    def tradeable
      self.class.candidates(@agent)
          .where(TRADEABLE_ON_SQL, fresh_from: @as_of - Quotes::MAX_STALENESS_DAYS, as_of: @as_of)
          .where.not(symbol: AssetTakeover.symbols_closed_by(@as_of))
    end
  end
end
