# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2026, 12, 24, 9)) }

  def priced(type, symbol, name = symbol, close: 100, volume: 1_000, on: Date.new(2026, 12, 23))
    seed_asset_values(create(type, symbol: symbol, name: name), [on]) { { close: close, volume: volume } }
  end

  def page(**params) = described_class.build(params: params, paginate: ->(assets) { [nil, assets.to_a] })
  def symbols(**) = page(**).assets.map(&:symbol)

  context "without an order asked for" do
    it "starts with what trades for the most money, then the main markets, and ends with what stopped trading" do
      priced(:stock, "KO", close: 60, volume: 1_000)
      priced(:etf, "SPY", close: 700, volume: 500)
      priced(:crypto, "BTC-USD", close: 50_000, volume: 200_000)
      priced(:commodity, "GC=F", volume: 9_000_000)
      %w[^AEX ^FCHI ^GSPC].each { |symbol| priced(:index, symbol, volume: 9_000_000) }
      priced(:stock, "FRCB", volume: 9_000_000, on: Date.new(2023, 5, 1))

      expect(symbols).to eq(%w[SPY BTC-USD KO ^GSPC ^FCHI GC=F ^AEX FRCB])
      expect(symbols(category: "index")).to eq(%w[^GSPC ^FCHI ^AEX])
    end

    it "lists a search like the search box does, the closest names first", :aggregate_failures do
      priced(:stock, "NG", "NovaGold Resources Inc.", volume: 90_000)
      priced(:etf, "GLD", "SPDR Gold Shares", volume: 80_000)
      priced(:commodity, "GC=F", "Gold", volume: 1)

      expect(symbols(search: " gold ")).to eq(%w[GC=F GLD NG])
      expect(symbols(search: "gold", category: "etf")).to eq(%w[GLD])
    end

    it "names the order after what it ranks", :aggregate_failures do
      expect([{}, { category: "crypto" }, { category: "index" }].map { page(**it).order.name }).to eq(%w[most_traded most_traded main])
      expect(page(category: "index", search: "cac").order.name).to eq("closest")
    end
  end

  it "counts the money traded on the day of the last close, where volumes add up to money", :aggregate_failures do
    priced(:stock, "KO", close: 60, volume: 1_000)
    priced(:crypto, "BTC-USD", close: 50_000, volume: 200_000)
    priced(:index, "^GSPC", close: 7_000, volume: 9_000_000)

    expect(page.money_traded.transform_keys { |id| Asset.find(id).symbol }).to eq("KO" => 60_000, "BTC-USD" => 200_000)
    expect(page(category: "index").money_traded).to be_nil
  end

  it "is cut short on the home page alone", :aggregate_failures do
    limits = [[true, {}], [false, {}], [true, { category: "stock" }]].map do |home, params|
      asked = nil
      described_class.build(params: params, home: home, short: true, paginate: lambda { |assets, limit: nil|
        asked = limit
        [nil, assets]
      })
      asked
    end

    expect(limits).to eq([10, nil, nil])
  end

  it "keeps the order asked for in a search", :aggregate_failures do
    priced(:stock, "AGLD", "Golden Age")
    priced(:stock, "GOLD", "Barrick Gold")

    expect(symbols(search: "gold")).to eq(%w[GOLD AGLD])
    expect(symbols(search: "gold", sort: "name")).to eq(%w[AGLD GOLD])
  end
end
