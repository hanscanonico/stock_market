# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::RelatedInstrumentsService do
  def symbols_related_to(symbol, limit: 3)
    described_class.call(asset: Asset.find_by_symbol(symbol), limit: limit).map(&:symbol)
  end

  context "with an instrument no guide lists" do
    before do
      %w[QAA QBB QCC QDD QEE].each { |symbol| create(:stock, symbol: symbol) }
      create(:stock, symbol: "QAB", currency: "EUR")
      create(:crypto, symbol: "QAC-USD")
    end

    it "links the next instruments of its category and currency" do
      expect(symbols_related_to("QAA")).to eq(%w[QBB QCC QDD])
    end

    it "wraps around to the start of the alphabet" do
      expect(symbols_related_to("QDD")).to eq(%w[QEE QAA QBB])
    end

    it "fills from other currencies of its category once its own runs out" do
      expect(symbols_related_to("QAA", limit: 5)).to eq(%w[QBB QCC QDD QEE QAB])
    end
  end

  context "with an instrument guides list beside others" do
    before do
      %w[GLD GLDX AGG BND].each { |symbol| create(:etf, symbol: symbol) }
      create(:index, symbol: "^GSPC")
    end

    # GLD shares three guides with AGG, two with BND and one with ^GSPC; VTI and VT are not in the database.
    it "ranks instruments by the guides they share, then fills with neighbours" do
      expect(symbols_related_to("GLD", limit: 4)).to eq(%w[AGG BND ^GSPC GLDX])
    end

    it "keeps only the most shared ones under the limit" do
      expect(symbols_related_to("GLD", limit: 2)).to eq(%w[AGG BND])
    end
  end
end
