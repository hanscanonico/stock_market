# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ShortlistOutcomesService do
  let(:friday) { Date.new(2026, 11, 6) }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:spy) { create(:etf, symbol: "SPY") }
  let(:up) { create(:stock, symbol: "PANW") }
  let(:down) { create(:stock, symbol: "NET") }

  before do
    close(spy, 0 => 100, 27 => 90, 28 => 104, 30 => 110)
    close(up, 0 => 50, 28 => 60, 29 => 65, 30 => 70)
    close(down, 0 => 50, 21 => 45, 30 => 30)
  end

  def close(asset, closes)
    closes.each { |day, price| create(:stock_value, asset: asset, date: friday + day, base_price: price) }
  end

  def rows = described_class.call(agent_ids: [opus.id])
  def row(analyst) = rows.find { |each| each.analyst == analyst }

  it "measures each name to its last close within four weeks, and the S&P 500 between the same closes", :aggregate_failures do
    decide(opus, on: friday, candidates: [offered("PANW", "Momentum Rider"), offered("NET", "Momentum Rider")],
                 picks: [])

    expect(row("momentum_5d")).to have_attributes(cases: 2, beat: 1, beat_pct: 50)
    expect(row("momentum_5d").change.to_f).to be_within(0.001).of((20 - 10) / 2.0)
    expect(row("momentum_5d").benchmark.to_f).to be_within(0.001).of((4 + 0) / 2.0)
  end

  it "counts a name offered again from the same close once" do
    candidates = [offered("PANW", "Momentum Rider")]
    decide(opus, on: friday, candidates: candidates, picks: [])
    decide(opus, on: friday + 1, candidates: candidates, picks: [])

    expect(row("momentum_5d")).to have_attributes(cases: 1)
  end

  it "leaves out the names the agent held" do
    decide(opus, on: friday, candidates: [offered("PANW", "Momentum Rider", held: true), offered("NET", "Dog Catcher")],
                 picks: [])

    expect(rows.map(&:analyst)).to eq(["dog_of_week"])
  end

  it "waits until the S&P 500 has closed four weeks after the name" do
    decide(opus, on: friday, candidates: [offered("PANW", "Momentum Rider")], picks: [])
    Assets::Value.where(asset: spy, date: [friday + 28, friday + 30]).delete_all

    expect(rows).to be_empty
  end

  context "with a company bought out for cash within the four weeks" do
    let(:target) { create(:stock, symbol: "TKO") }

    before do
      stub_const("AssetTakeover::REGISTRY",
                 "TKO" => AssetTakeover.new(symbol: "TKO", closed_on: friday + 10, cash_per_share: BigDecimal("60")))
      close(target, 0 => 50, 7 => 59)
      decide(opus, on: friday, candidates: [offered("TKO", "All Weather")], picks: [])
    end

    it "holds the deal's cash to the end, against the S&P 500 over the full four weeks", :aggregate_failures do
      expect(row("all_weather")).to have_attributes(cases: 1, beat: 1, paid_out: 1, left_out: 0)
      expect([row("all_weather").change, row("all_weather").benchmark].map(&:to_f)).to eq([20.0, 4.0])
    end

    it "waits for the end of the four weeks" do
      Assets::Value.where(asset: spy, date: [friday + 28, friday + 30]).delete_all

      expect(rows).to be_empty
    end
  end

  it "takes a deal that closes after the four weeks for none" do
    stub_const("AssetTakeover::REGISTRY",
               "PANW" => AssetTakeover.new(symbol: "PANW", closed_on: friday + 29, cash_per_share: BigDecimal("99")))
    decide(opus, on: friday, candidates: [offered("PANW", "Momentum Rider")], picks: [])

    expect(row("momentum_5d")).to have_attributes(change: 20, paid_out: 0)
  end

  it "leaves out a name with no close in the last week of the four and no known deal", :aggregate_failures do
    close(create(:stock, symbol: "GONE"), 0 => 10, 20 => 11)
    decide(opus, on: friday, candidates: [offered("GONE", "Dog Catcher"), offered("NET", "Dog Catcher")], picks: [])

    expect(row("dog_of_week")).to have_attributes(cases: 1, left_out: 1)
    expect(row("dog_of_week").change.to_f).to eq(-10.0)
  end
end
