# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::UniverseService do
  let(:agent) { create(:arena_agent) }
  let(:today) { Date.current }

  it "includes an asset with a fresh price" do
    fresh = create(:stock, symbol: "FRESH")
    create(:stock_value, asset: fresh, date: today - 1)
    create(:stock_value, asset: fresh, date: today)

    expect(described_class.call(agent: agent, as_of: today)).to include(fresh)
  end

  it "excludes an asset whose price is older than MAX_STALENESS_DAYS" do
    stale = create(:stock, symbol: "STALE")
    create(:stock_value, asset: stale, date: today - 20)
    create(:stock_value, asset: stale, date: today - 10)

    expect(described_class.call(agent: agent, as_of: today)).not_to include(stale)
  end

  it "excludes an asset with only a single price row" do
    single = create(:stock, symbol: "SINGLE")
    create(:stock_value, asset: single, date: today)

    expect(described_class.call(agent: agent, as_of: today)).not_to include(single)
  end

  it "excludes a fresh FX pair" do
    pair = create(:foreign_exchange, symbol: "EURJPY=X", quote_currency: "JPY")
    create(:stock_value, asset: pair, date: today - 1)
    create(:stock_value, asset: pair, date: today)

    expect(described_class.call(agent: agent, as_of: today)).not_to include(pair)
  end

  context "with a category-narrowed agent (e.g. goldbug-style config)" do
    it "still applies the freshness filter within the narrowed category" do
      narrowed_agent = create(:arena_agent, config: { "universe_category" => "commodity" })
      fresh_commodity = create(:asset, symbol: "GOLD", assetable: build(:assets_commodity))
      create(:stock_value, asset: fresh_commodity, date: today - 1)
      create(:stock_value, asset: fresh_commodity, date: today)
      stale_commodity = create(:asset, symbol: "SILVER", assetable: build(:assets_commodity))
      create(:stock_value, asset: stale_commodity, date: today - 20)
      create(:stock_value, asset: stale_commodity, date: today - 10)
      fresh_stock = create(:stock, symbol: "NOTCOMMODITY")
      create(:stock_value, asset: fresh_stock, date: today - 1)
      create(:stock_value, asset: fresh_stock, date: today)

      universe = described_class.call(agent: narrowed_agent, as_of: today)

      expect(universe).to include(fresh_commodity)
      expect(universe).not_to include(stale_commodity)
      expect(universe).not_to include(fresh_stock)
    end
  end
end
