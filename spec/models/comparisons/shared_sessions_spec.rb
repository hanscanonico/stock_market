# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comparisons::SharedSessions do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2026, 12, 24) }
  let(:days) { [Date.new(2025, 12, 24), Date.new(2026, 12, 17), Date.new(2026, 12, 23)] }
  let(:stock) { priced(create(:stock, currency: "USD"), 100, 120, 126) }
  let(:etf) { priced(create(:etf, currency: "USD"), 200, 250, 240) }

  def priced(asset, *closes)
    seed_asset_values(asset, days) { |_, i| { close: closes[i] } }
    asset
  end

  def cells(*assets, **) = described_class.new(assets, today: today).returns_strip(**).index_by { it[:key] }

  it "gives what both returned over each period, between the same two days", :aggregate_failures do
    strip = cells(stock, etf)

    expect(strip["1w"]).to include(changes: [5, -4], from: days.second, until: days.last, available: true)
    expect(strip["1y"]).to include(changes: [26, 20], from: days.first, until: days.last, available: true)
  end

  it "has the periods of a single instrument" do
    expect(cells(stock, etf).keys).to eq(Assets::ReturnsStripService.call(asset: stock).pluck(:key))
  end

  it "says which periods begin in a hole of the prices" do
    expect(cells(stock, etf)["1m"]).to include(changes: [nil, nil], available: false)
  end

  it "gives the change of two rates in points" do
    ten_years, three_months = [[4.0, 5.0, 5.2], [3.6, 4.4, 4.3]].map { priced(create(:interest_rate), *it) }

    expect(cells(ten_years, three_months, points: true)["1y"][:changes]).to eq([1.2, 0.7])
  end

  it "converts the closes of both, but not a rate", :aggregate_failures do
    priced(create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD"), 1, 1, 1.2)
    rate = priced(create(:interest_rate, currency: "USD"), 4, 5, 6)

    expect(cells(stock, etf, currency: "EUR")["1y"][:changes]).to eq([5, 0])
    expect(cells(stock, rate, currency: "EUR")["1y"][:changes]).to eq([5, 50])
  end

  it "counts back from the last close of a company bought out days ago", :aggregate_failures do
    travel_to Time.utc(2026, 12, 30, 17)
    takeover = AssetTakeover.new(symbol: stock.symbol, closed_on: days.last, cash_per_share: 126.to_d)
    { stock => 105, etf => 250 }.each { |asset, close| seed_asset_values(asset, [Date.new(2026, 12, 16)]) { { close: close } } }
    week = -> { described_class.new([stock, etf]).returns_strip.first }

    expect(week.call).to include(available: false)
    stub_const("AssetTakeover::REGISTRY", { stock.symbol => takeover })
    expect(week.call).to include(changes: [20, -4], from: Date.new(2026, 12, 16))
    expect(described_class.new([stock, etf], today: days.last - 1).returns_strip.first[:from]).to be_nil
  end

  it "has no date without a session in common" do
    other = create(:stock)
    seed_asset_values(other, [Date.new(2026, 12, 20)])

    expect(described_class.new([stock, other], today: today).dates).to be_empty
  end
end
