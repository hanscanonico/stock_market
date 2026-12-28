# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::Rotation do
  let(:today) { Date.new(2026, 6, 30) }
  let(:market) { Arena::StoredMarket.new }
  let(:assets) { Asset.order(:id).to_a }

  # A month ago, then today.
  def fund(symbol, before, now)
    seed_asset_values(create(:etf, symbol: symbol), [today << 2, today << 1, today]) { |day, _i| { close: day == today ? now : before } }
  end

  def targets(on: today, **settings)
    config = { symbols: %w[AAA BBB CCC], top_n: 2, months: 1, **settings }
    described_class.new(config: config).targets(assets, market: market, on: on).to_h { |asset, part| [asset.symbol, part.to_f] }
  end

  before do
    { "AAA" => [100, 105], "BBB" => [100, 120], "CCC" => [100, 90], "OTHER" => [100, 500] }.each { |symbol, closes| fund(symbol, *closes) }
  end

  it "holds in equal parts those of its list that rose the most" do
    expect(targets).to eq("BBB" => 0.5, "AAA" => 0.5)
  end

  it "holds one that fell too, unless it has something to fall back on", :aggregate_failures do
    all = { top_n: 4, symbols: %w[AAA BBB CCC] }

    expect(targets(**all)).to eq("BBB" => 0.25, "AAA" => 0.25, "CCC" => 0.25)
    expect(targets(**all, refuge: "cash")).to eq("BBB" => 0.25, "AAA" => 0.25)
    expect(targets(**all, refuge: "OTHER")).to eq("BBB" => 0.25, "AAA" => 0.25, "OTHER" => 0.25)
  end

  it "gives what it falls back on every place left by those that fell, besides its own", :aggregate_failures do
    fund("DDD", 100, 99)

    expect(targets(symbols: %w[AAA CCC DDD], top_n: 3, refuge: "AAA").transform_values { it.round(4) }).to eq("AAA" => 1.0)
    expect(targets(symbols: %w[CCC DDD], refuge: "GONE")).to be_empty
  end

  it "keeps one that stayed where it was" do
    fund("FLAT", 100, 100)

    expect(targets(symbols: %w[CCC FLAT], refuge: "OTHER")).to eq("FLAT" => 0.5, "OTHER" => 0.5)
  end

  it "makes no choice while it has nothing to compare" do
    rotation = described_class.new(config: { symbols: %w[AAA BBB], top_n: 1, months: 3, refuge: "cash" })

    expect(rotation.targets(assets, market: market, on: today)).to be_nil
  end

  it "compares with the last close that is a full month old", :aggregate_failures do
    asset = Asset.find_by(symbol: "CCC")
    seed_asset_values(asset, [Date.new(2026, 5, 29), Date.new(2026, 6, 1)]) { |day, _i| { close: day.month == 5 ? 50 : 1 } }
    expect(targets(top_n: 1)).to eq("BBB" => 1.0)

    Assets::Value.where(asset: asset, date: Date.new(2026, 5, 30)).delete_all
    expect(targets(top_n: 1)).to eq("CCC" => 1.0)
  end

  it "leaves out an asset without prices that old, or whose old close was no price", :aggregate_failures do
    create(:etf, symbol: "NEW").tap { |asset| seed_asset_values(asset, [today - 5, today]) { |day, _i| { close: day == today ? 900 : 100 } } }
    fund("ZERO", 0, 10)

    expect(targets(symbols: %w[AAA NEW ZERO])).to eq("AAA" => 0.5)
  end

  it "settles a tie by the order in which the assets came", :aggregate_failures do
    fund("TIE", 100, 120)

    expect(targets(symbols: %w[TIE BBB], top_n: 1)).to eq("BBB" => 1.0)
  end
end
