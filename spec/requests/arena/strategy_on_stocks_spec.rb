# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena strategy on every US stock" do
  # By stock: what the strategy left, then what holding left.
  let(:results) do
    { "KO" => [90_000, 80_000], "PEP" => [150_000, 60_000], "MCD" => [120_000, 300_000], "NVDA" => [400_000, 4_000_000] }
  end

  def section_tables = response.parsed_body.css("table").select { |table| table.at_css("caption") }

  def lists
    section_tables.to_h do |table|
      [table.at_css("caption").text, table.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }]
    end
  end

  before do
    allow(Arena::RuleTemplate).to receive(:all).and_return([Arena::RuleTemplate.find("golden_cross")])
    create(:arena_backtest, :example, example_key: "golden_cross")
    results.each do |symbol, (value, holding)|
      asset = Asset.find_by(symbol: symbol) || create(:stock, symbol: symbol)
      asset.update!(name: "#{symbol} Inc.")
      create(:arena_stock_result, example_symbol: symbol, final_value: value, holding_value: holding)
    end
    allow(Arena::StockResult).to receive(:stocks).and_return(Asset.where(symbol: results.keys))
  end

  it "says how often the strategy made more than holding, and what it typically made", :aggregate_failures do
    get "/alpha-arena/examples/golden-cross"

    expect(response.parsed_body.at_css("h2#on_stocks").text).to eq("On 4 US stocks, one at a time")
    expect(response.parsed_body.css("p").map { |line| line.text.squish }).to include(
      "Over ten years, “Golden cross” made more than simply holding on 50% of these stocks. It typically turned $100,000 " \
      "into $135,000, against $190,000 for holding. Its worst drop was smaller on 100% of them."
    )
    expect(response.parsed_body.css("a").pluck("href")).to include("/alpha-arena/buy-and-hold", "/instruments/NVDA")
  end

  it "gives the same count to the pages that only quote it" do
    expect(Arena::StrategyOnStocks.tally(Arena::RuleTemplate.find("golden_cross"))).to have_attributes(total: 4, beat_pct: 50)
  end

  it "lists the stocks where it helped and cost the most, by how many times holding's amount" do
    get "/alpha-arena/examples/golden-cross"

    expect(lists).to eq(
      "Where it helped the most" => [["PEP Inc.", "$150,000", "$60,000"], ["KO Inc.", "$90,000", "$80,000"]],
      "Where it cost the most" => [["NVDA Inc.", "$400,000", "$4,000,000"], ["MCD Inc.", "$120,000", "$300,000"]]
    )
  end

  it "leaves out a stock whose symbol changed since its test" do
    Asset.find_by(symbol: "PEP").update!(symbol: "PEPX")
    allow(Arena::StockResult).to receive(:stocks).and_return(Asset.where(symbol: %w[KO MCD NVDA]))
    get "/alpha-arena/examples/golden-cross"

    expect(lists["Where it helped the most"].map(&:first)).to eq(["KO Inc."])
  end

  it "leaves out a list without any stock" do
    Arena::StockResult.update_all(final_value: 50_000)
    get "/alpha-arena/examples/golden-cross"

    expect(lists.keys).to eq(["Where it cost the most"])
  end

  it "is in French too" do
    get "/fr/alpha-arena/examples/golden-cross"

    expect(lists.keys).to eq(["Là où elle a le plus aidé", "Là où elle a le plus coûté"])
  end

  it "stays off a single asset's test, and waits for the study", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "AAPL")
    get "/alpha-arena/examples/golden-cross/aapl"
    expect(section_tables).to be_empty

    Arena::StockResult.where(example_symbol: %w[KO PEP]).delete_all
    get "/alpha-arena/examples/golden-cross"
    expect(response).to have_http_status(:ok)
    expect(section_tables).to be_empty
  end
end
