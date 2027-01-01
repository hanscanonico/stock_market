# frozen_string_literal: true

module Contests
  # The US stocks and funds a player may pick: one currency and one closing time (ADR 0069).
  module Universe
    CATEGORIES = %w[stock etf].freeze

    def self.assets
      Asset.by_type(CATEGORIES).where(currency: "USD").where.not("assets.symbol LIKE '%.%'")
           .where.not(symbol: Asset.symbols_with_fate)
    end

    def self.pickable(on: Date.current)
      assets.recently_priced.where.not(symbol: AssetTakeover.symbols_closed_by(on))
    end

    # The US stocks the Arena's monkeys draw from on +day+ (ADR 0046), without a record made after it.
    def self.monkey_pool(day)
      Arena::UniverseService.new(as_of: day).tradeable.where(id: assets.by_type(:stock).select(:id))
                            .where(created_at: ...day.next_day.beginning_of_day).reorder(:id)
    end
  end
end
