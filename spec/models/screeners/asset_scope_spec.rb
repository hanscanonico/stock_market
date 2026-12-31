# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::AssetScope do
  def asset_with_bars_until(date)
    create(:stock).tap do |asset|
      [date - 1, date].each { |day| create(:stock_value, asset: asset, date: day) }
    end
  end

  it "scans an asset with a bar in the last 10 days" do
    fresh = asset_with_bars_until(Date.current - 10)

    expect(described_class.for("stock")).to include(fresh)
  end

  it "leaves out an asset whose newest bar is older, such as a retired symbol" do
    retired = asset_with_bars_until(Date.current - 11)

    expect(described_class.for("all")).not_to include(retired)
  end

  it "leaves out a company from the day its takeover closes", :aggregate_failures do
    bought = asset_with_bars_until(Date.current)
    takeover = ->(closed_on) { AssetTakeover.new(symbol: bought.symbol, closed_on: closed_on, cash_per_share: 50.to_d) }

    stub_const("AssetTakeover::REGISTRY", { bought.symbol => takeover.call(Date.tomorrow) })
    expect(described_class.for("all")).to include(bought)

    stub_const("AssetTakeover::REGISTRY", { bought.symbol => takeover.call(Date.current) })
    expect(described_class.for("all")).not_to include(bought)
  end

  it "leaves out an asset with a single bar" do
    listed_today = create(:stock)
    create(:stock_value, asset: listed_today, date: Date.current)

    expect(described_class.for("all")).not_to include(listed_today)
  end

  describe "a watchlist" do
    let(:user) { create(:user) }
    let(:watched) { asset_with_bars_until(Date.current) }

    before do
      create(:watchlist_item, user: user, asset: watched)
      create(:watchlist_item, asset: asset_with_bars_until(Date.current))
    end

    it "scans what the user watches, and nothing another user does" do
      expect(described_class.for("watchlist", user: user)).to contain_exactly(watched)
    end

    it "leaves out a retired symbol still on it" do
      create(:watchlist_item, user: user, asset: asset_with_bars_until(Date.current - 11))

      expect(described_class.for("watchlist", user: user)).to contain_exactly(watched)
    end

    it "is empty without a user" do
      expect(described_class.for("watchlist")).to be_empty
    end
  end
end
