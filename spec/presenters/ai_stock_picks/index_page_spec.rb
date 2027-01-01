# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiStockPicks::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  subject(:page) { described_class.build }

  before do
    travel_to(Time.utc(2026, 3, 2, 22))
    seed_ai_stock_picks
  end

  def rounded(summary) = summary.to_h.transform_values { it.is_a?(Float) ? it.round(4) : it }

  it "averages the lists over each period beside SPY and QQQ, and counts those ahead", :aggregate_failures do
    expect(page.summaries.map(&:key)).to eq([6, 12, 24, :now])
    expect(rounded(page.summary_of(12))).to eq(key: 12, count: 2, stock: 1.5, index: 1.05, nasdaq: 1.1, ahead: 2,
                                               ahead_of_nasdaq: 2)
    expect(rounded(page.summary_of(:now))).to eq(key: :now, count: 3, stock: 1.55, index: 1.0333, nasdaq: 1.0667,
                                                 ahead: 3, ahead_of_nasdaq: 3)
    expect(page.last_date).to eq(Date.new(2026, 2, 27))
    expect(page).to be_shown
  end

  it "sets apart the lists without a first year yet, and compares how many are ahead", :aggregate_failures do
    expect(page.recent.map { it.list.key }).to eq(%w[young])
    expect(rounded(page.recent_summary)).to include(count: 1, ahead: 1, ahead_of_nasdaq: 1)
    expect(page.trend).to eq(:as_many)
  end

  it "sees fewer recent lists ahead once a smaller share of them is" do
    Assets::Value.where(asset: Asset.find_by(symbol: "BBB")).where(date: Date.new(2026, 2, 27)).update_all(close: 10)

    expect(page.trend).to eq(:fewer)
  end

  it "sees more recent lists ahead once a larger share of them is" do
    Assets::Value.where(asset: Asset.find_by(symbol: "AAA"), date: Date.new(2025, 1, 6)..Date.new(2025, 1, 8))
                 .update_all(close: 200)

    expect([page.summary_of(12).ahead, page.trend]).to eq([1, :more])
  end

  it "counts a list from three months old and with 80% of it priced, and gives each publisher a line", :aggregate_failures do
    stub_const("AiStockPicks::LISTS", AiStockPicks::LISTS + [ai_pick_list("fresh", "2026-01-15", { "AAA" => 1 }),
                                                             ai_pick_list("unpriced", "2025-01-04", { "AAA" => 3, "GON" => 1 })])

    expect(page.counted.map { it.list.key }).to eq(%w[old weighted young])
    expect(page.outcomes.to_h { [it.list.key, it.uncounted] }).to include("fresh" => :young, "unpriced" => :few_priced)
    expect(page.publishers.map { [it.key, it.count] }).to eq([["Pub old", 1], ["Pub weighted", 1], ["Pub young", 1]])
    expect(page.random_behind).to eq(0)
  end

  it "lists newest first, and the names, stocks missing and chance", :aggregate_failures do
    expect(page.newest_first.map { it.list.key }).to eq(%w[waiting young weighted old])
    expect(page.names.map { [it.symbol, it.count] }).to eq([["BBB", 3], ["AAA", 2], ["GON", 1], ["TKO", 1]])
    expect(page.most_named.symbol).to eq("BBB")
    expect([page.missing, page.priced_count, page.symbol_count]).to eq([%w[GON], 3, 4])
    expect([page.beat_most, page.ranked.size, page.list_count]).to eq([3, 3, 4])
    expect([page.name_of("GON"), page.name_of("AAA"), page.name_in_text("AAA")]).to eq(["Gone Co", "Aaa Co", "Aaa Co"])
    stub_const("SymbolsNames::StockNames::NAMES", { "AAA" => { name: "Aaa Corporation", in_text: "Aaa" } })
    expect(page.name_in_text("AAA")).to eq("Aaa")
    expect(page.takeover("GON").closed_on).to eq(Date.new(2025, 6, 2))
  end

  it "counts two share classes of a company as one name" do
    stub_const("AiStockPicks::LISTS", [ai_pick_list("a", "2025-01-06", { "GOOG" => 1 }),
                                       ai_pick_list("b", "2025-01-06", { "GOOGL" => 1, "GOOG" => 1 })])

    expect(page.names.map { [it.symbol, it.count] }).to eq([["GOOGL", 2]])
  end

  describe ".standing" do
    it "calls two averages level within two whole points as shown, on either side", :aggregate_failures do
      expect(described_class.standing(1.52, 1.50)).to eq(:level)
      expect(described_class.standing(1.48, 1.50)).to eq(:level)
      expect(described_class.standing(1.524, 1.496)).to eq(:level)
      expect(described_class.standing(1.526, 1.504)).to eq(:ahead)
      expect(described_class.standing(1.53, 1.50)).to eq(:ahead)
      expect(described_class.standing(1.47, 1.50)).to eq(:behind)
    end
  end

  it "shows nothing before any close" do
    Assets::Value.delete_all

    expect(page).not_to be_shown
  end
end
