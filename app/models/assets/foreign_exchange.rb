# frozen_string_literal: true

module Assets
  class ForeignExchange < ApplicationRecord
    include Assetable

    def self.category_name = "foreign_exchange"

    def close_on(date)
      asset_values.on_or_before(date).where("close > 0").order(date: :desc).pick(:close)
    end

    def self.counterpart_currencies(currency)
      via_quote = where(quote_currency: currency).pluck(:base_currency)
      via_base  = where(base_currency: currency).pluck(:quote_currency)
      ([currency] + via_quote + via_base).uniq.compact.sort
    end

    # [pair, inverted]: divide by the rate when inverted (USD→EUR via EURUSD), else multiply (USD→JPY
    # via USDJPY). The pair quoted in +from+ wins, matching .pairs_by_counterpart.
    def self.pair_between(from:, to:)
      pairs_between(from: from, to: to).first
    end

    # All candidates in preference order, so callers can fall back when one is unusable (e.g. stale).
    def self.pairs_between(from:, to:)
      candidates = []

      pair = eager_load(:asset).find_by(base_currency: to, quote_currency: from)
      candidates << [pair, true] if pair

      pair = eager_load(:asset).find_by(base_currency: from, quote_currency: to)
      candidates << [pair, false] if pair

      candidates
    end

    # Pairs quoted in +currency+ win over pairs based in it, matching .pair_between.
    def self.pairs_by_counterpart(currency)
      pairs = eager_load(:asset).where(base_currency: currency)
                                .or(eager_load(:asset).where(quote_currency: currency))
      by_counterpart = {}
      pairs.each do |pair|
        by_counterpart[pair.base_currency] = pair if pair.quote_currency == currency
        by_counterpart[pair.quote_currency] ||= pair if pair.base_currency == currency
      end
      by_counterpart.except(currency)
    end
  end
end
