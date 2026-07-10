# frozen_string_literal: true

module Assets
  class ForeignExchange < ApplicationRecord
    include Assetable

    # base_currency and quote_currency remain on this table (FX-specific columns)
    def self.category_name = "foreign_exchange"

    # Every currency reachable from +currency+ through a stored FX pair,
    # plus the currency itself, sorted.
    def self.counterpart_currencies(currency)
      via_quote = where(quote_currency: currency).pluck(:base_currency)
      via_base  = where(base_currency: currency).pluck(:quote_currency)
      ([currency] + via_quote + via_base).uniq.compact.sort
    end

    # The stored pair covering a conversion +from+ one currency +to+ another.
    # Returns [pair, inverted]; callers multiply prices by the pair's rate when
    # inverted is false, divide when true. Nil when no pair links the two.
    #
    # EURUSD=X: base=EUR, quote=USD → rate = USD per 1 EUR
    #   USD→EUR: price / rate → inverted
    # USDJPY=X: base=USD, quote=JPY → rate = JPY per 1 USD
    #   USD→JPY: price * rate → not inverted
    #
    # When both directions are stored, the pair quoted in +from+ wins,
    # matching .pairs_by_counterpart preference.
    def self.pair_between(from:, to:)
      pairs_between(from: from, to: to).first
    end

    # Every stored [pair, inverted] covering the conversion, in .pair_between
    # preference order, so callers can fall back when the preferred pair is
    # unusable (e.g. stale price).
    def self.pairs_between(from:, to:)
      candidates = []

      pair = eager_load(:asset).find_by(base_currency: to, quote_currency: from)
      candidates << [pair, true] if pair

      pair = eager_load(:asset).find_by(base_currency: from, quote_currency: to)
      candidates << [pair, false] if pair

      candidates
    end

    # One record for every FX pair touching +currency+, keyed by the pair's
    # other currency. Pairs quoted in +currency+ win over pairs based in it,
    # matching .pair_between preference.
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
