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

    # One record for every FX pair touching +currency+, keyed by the pair's
    # other currency. Pairs quoted in +currency+ win over pairs based in it,
    # matching Currencies::ConverterService#find_fx_pair preference.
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
