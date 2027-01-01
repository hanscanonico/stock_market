# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiStockPicks::ResultsService do
  include ActiveSupport::Testing::TimeHelpers

  subject(:result) { described_class.call }

  before do
    travel_to(Time.utc(2026, 3, 2, 22))
    seed_ai_stock_picks
  end

  def outcome(key) = result.outcomes.find { it.list.key == key }
  def figures(move) = [move.to, move.stock, move.index, move.nasdaq].map { it.is_a?(Float) ? it.round(4) : it }

  it "buys each list at the close of the first session after the day of its article", :aggregate_failures do
    expect(result.newest).to eq(Date.new(2026, 2, 27))
    expect(result.outcomes.map { [it.list.key, it.start] }).to eq(
      [["old", Date.new(2024, 1, 8)], ["weighted", Date.new(2025, 1, 6)], ["young", Date.new(2025, 9, 2)],
       ["waiting", nil]]
    )
    expect(outcome("waiting")).to have_attributes(holdings: [], moves: {}, now: nil, beaten_share: nil)
  end

  it "follows a list in equal parts over each period that is over, beside SPY and QQQ", :aggregate_failures do
    moves = outcome("old").moves
    expect(moves.keys).to eq([6, 12, 24, :now])
    expect(figures(moves[6])).to eq([Date.new(2024, 7, 8), 1.5, 1.0, 1.0])
    expect(figures(moves[12])).to eq([Date.new(2025, 1, 8), 1.5, 1.1, 1.2])
    expect(figures(moves[24])).to eq([Date.new(2026, 1, 8), 1.95, 1.1, 1.2])
    expect(figures(moves[:now])).to eq([Date.new(2026, 2, 27), 1.95, 1.1, 1.2])
    expect(moves[:now]).to be_ahead.and(be_ahead_of_nasdaq)
  end

  it "ends a period that falls on a weekend at the session before, and counts a list with the stocks priced alone",
     :aggregate_failures do
    found = outcome("weighted")
    expect(figures(found.moves[6])).to eq([Date.new(2025, 7, 4), 1.5, 1.0, 1.0])
    expect(found.moves.keys).to eq([6, 12, :now])
    expect(found.priced.map(&:symbol)).to eq(%w[AAA])
    expect(found.missing.map { [it.symbol, it.weight] }).to eq([["GON", 1.0]])
  end

  it "counts a stock bought for cash at the deal's price, and a young list only until now", :aggregate_failures do
    found = outcome("young")
    expect(found.moves.keys).to eq([:now])
    expect(found.holdings.to_h { [it.symbol, it.growth.round(4)] }).to eq({ "BBB" => 0.9, "TKO" => 1.5 })
    expect(figures(found.now)).to eq([Date.new(2026, 2, 27), 1.2, 1.0, 1.0])
    expect(found.beaten_share).to eq(100.0)
  end

  it "draws random lists of as many priced stocks from the S&P 500 of the article's day", :aggregate_failures do
    allow(StockPicksRaces::Draws).to receive(:of).and_call_original

    expect(outcome("weighted").beaten_share).to be_between(70, 90)
    expect(StockPicksRaces::Draws).to have_received(:of).with(
      Zlib.crc32("weighted"), match("AAA" => 50.0, "BBB" => be_within(1e-9).of(-10), "M1" => 0.0, "M2" => 0.0, "M3" => 0.0),
      size: 1
    )
  end

  it "counts a stock whose shares were cancelled at nothing from that day, with or without a close" do
    stub_const("AiStockPicks::LISTS", [ai_pick_list("bust", "2024-01-05", { "AAA" => 1, "BST" => 1 })])
    stub_const("AiStockPicks::WIPED_OUT", { "BST" => Date.new(2024, 10, 1) })

    expect(outcome("bust").moves.transform_values { it.stock.round(4) }).to eq(6 => 2.0, 12 => 1.0, 24 => 1.5, :now => 1.5)
  end

  it "counts a stock not stored here at the closes in the file, and at what a deal in shares paid from its day" do
    stub_const("AiStockPicks::LISTS", [ai_pick_list("outside", "2024-01-05", { "AAA" => 1, "OUT" => 1 })])
    stub_const("AiStockPicks::CLOSES", { "OUT" => { Date.new(2024, 1, 8) => 10.to_d, Date.new(2024, 7, 8) => 12.to_d,
                                                    Date.new(2025, 1, 8) => 15.to_d } })
    stub_const("AiStockPicks::DEALS", { "OUT" => [Date.new(2025, 6, 2), 20.to_d] })

    moves = outcome("outside").moves.transform_values { it.stock.round(4) }
    expect(moves).to eq(6 => 1.6, 12 => 1.75, 24 => 2.5, :now => 2.5)
  end

  it "waits for a first close" do
    Assets::Value.delete_all

    expect(result).to be_nil
  end
end
