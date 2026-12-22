# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PurchaseOutcomesService do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:agent) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week") }
  let(:round) { create(:arena_round, agent: agent, started_on: monday, ends_on: monday + 6) }
  let(:stock) { create(:stock, symbol: "PANW") }

  before { close(create(:etf, symbol: "SPY"), 0 => 100, 1 => 102, 2 => 104, 3 => 110, 8 => 200) }

  def close(asset, closes)
    closes.each { |day, price| create(:stock_value, asset: asset, date: monday + day, base_price: price) }
  end

  def buy(asset, day: 0, sold: nil, in_round: round)
    create(:arena_position, round: in_round, asset: asset, entry_date: monday + day, entry_price: 1,
                            status: sold ? "closed" : "open", exit_date: sold && (monday + sold), exit_price: sold && 9)
  end

  def outcomes(on: monday + 3) = described_class.call(agent_ids: [agent.id], on: on)

  it "measures a sold position between the stored closes of the two days, whatever the ledger paid" do
    close(stock, 0 => 50, 2 => 60, 3 => 90)
    buy(stock, sold: 2)

    expect(outcomes.sole).to have_attributes(asset_id: stock.id, bought: 1, measured: 1, beat: 1, change: 20,
                                             benchmark: 4, since: monday)
  end

  it "measures an open position to the newest close" do
    close(stock, 0 => 50, 3 => 55)
    buy(stock)

    expect(outcomes.sole).to have_attributes(change: 10, benchmark: 10, beat: 0)
  end

  it "stops at the end of a finished round" do
    close(stock, 0 => 50, 3 => 55, 8 => 500)
    buy(stock)

    expect(outcomes(on: monday + 8).sole.change).to eq(10)
  end

  it "compares a stock that stopped trading over the days it traded" do
    close(stock, 0 => 50, 1 => 51)
    buy(stock)

    expect(outcomes.sole).to have_attributes(change: 2, benchmark: 2, beat: 0)
  end

  it "counts a purchase without a later close, but does not measure it" do
    close(stock, 0 => 50, 3 => 55)
    buy(stock)
    buy(stock, day: 3)

    expect(outcomes.sole).to have_attributes(bought: 2, measured: 1, change: 10)
  end

  it "gives no change for an asset with nothing to measure" do
    close(stock, 3 => 55)
    buy(stock, day: 3)

    expect(outcomes.sole).to have_attributes(bought: 1, measured: 0, beat: 0, change: nil, benchmark: nil)
  end

  it "puts the asset bought most often first and leaves other agents out" do
    other = create(:stock, symbol: "NET")
    [stock, other].each { |asset| close(asset, 0 => 50, 3 => 55) }
    buy(stock)
    2.times { buy(other) }
    3.times { buy(stock, in_round: create(:arena_round, started_on: monday, ends_on: monday + 6)) }

    expect(outcomes.map { |row| [row.asset_id, row.bought] }).to eq([[other.id, 2], [stock.id, 1]])
  end

  it "has nothing to say without agents or prices" do
    expect(described_class.call(agent_ids: [], on: monday)).to eq([])
    expect(described_class.call(agent_ids: [agent.id], on: nil)).to eq([])
  end
end
