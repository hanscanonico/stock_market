# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ForeignExchange do
  describe ".counterpart_currencies" do
    it "returns the currency itself plus every currency reachable through a stored pair, sorted" do
      create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
      create(:foreign_exchange, base_currency: "USD", quote_currency: "JPY")
      create(:foreign_exchange, base_currency: "GBP", quote_currency: "CHF")

      expect(described_class.counterpart_currencies("USD")).to eq(%w[EUR JPY USD])
    end

    it "returns only the currency itself with no pairs stored" do
      expect(described_class.counterpart_currencies("USD")).to eq(%w[USD])
    end

    it "deduplicates a counterpart reachable via both directions" do
      create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
      create(:foreign_exchange, base_currency: "USD", quote_currency: "EUR")

      expect(described_class.counterpart_currencies("USD")).to eq(%w[EUR USD])
    end
  end

  describe ".pairs_by_counterpart" do
    it "keys each pair by the currency on the other side" do
      eur_usd = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")
      usd_jpy = create(:foreign_exchange, base_currency: "USD", quote_currency: "JPY")
      create(:foreign_exchange, base_currency: "GBP", quote_currency: "CHF")

      pairs = described_class.pairs_by_counterpart("USD")

      expect(pairs.keys).to contain_exactly("EUR", "JPY")
      expect(pairs["EUR"]).to eq(eur_usd.assetable)
      expect(pairs["JPY"]).to eq(usd_jpy.assetable)
    end

    it "prefers the pair quoted in the currency over the pair based in it" do
      create(:foreign_exchange, base_currency: "USD", quote_currency: "EUR")
      eur_usd = create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD")

      expect(described_class.pairs_by_counterpart("USD")["EUR"]).to eq(eur_usd.assetable)
    end

    it "excludes the identity pairing for the currency itself" do
      create(:foreign_exchange, base_currency: "USD", quote_currency: "USD")

      expect(described_class.pairs_by_counterpart("USD")).to be_empty
    end
  end
end
