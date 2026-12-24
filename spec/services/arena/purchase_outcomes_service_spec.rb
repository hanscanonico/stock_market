# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PurchaseOutcomesService do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:round) { create(:arena_round, started_on: monday, ends_on: monday + 6) }
  let(:stock) { create(:stock, symbol: "PANW") }
  let(:spy) { create(:etf, symbol: "SPY") }

  def close(asset, closes)
    closes.each { |day, price| create(:stock_value, asset: asset, date: monday + day, base_price: price) }
  end

  def buy(asset, day: 0, sold: nil, in_round: round)
    create(:arena_position, round: in_round, asset: asset, entry_date: monday + day, entry_price: 1,
                            status: sold ? "closed" : "open", exit_date: sold && (monday + sold), exit_price: sold && 9)
  end

  def outcomes = described_class.call(round_ids: [round.id])

  context "with the S&P 500 up to date" do
    before { close(spy, 0 => 100, 1 => 102, 2 => 104, 3 => 110) }

    it "measures a sold position between the stored closes of the two days, whatever the ledger paid" do
      close(stock, 0 => 50, 2 => 60, 3 => 90)
      buy(stock, sold: 2)

      expect(outcomes.sole).to have_attributes(asset_id: stock.id, bought: 1, measured: 1, beat: 1, change: 20,
                                               benchmark: 4, since: monday)
    end

    it "can leave out what was sold", :aggregate_failures do
      close(stock, 0 => 50, 2 => 60, 3 => 55)
      buy(stock)
      buy(stock, sold: 2)
      buy(spy, sold: 2)

      expect(outcomes.to_h { |row| [row.asset_id, row.change] }).to eq(stock.id => 15, spy.id => 4)
      held = described_class.call(round_ids: [round.id], still_held: true)
      expect(held.sole).to have_attributes(asset_id: stock.id, bought: 1, change: 10)
    end

    it "measures an open position to the newest close" do
      close(stock, 0 => 50, 3 => 55)
      buy(stock)

      expect(outcomes.sole).to have_attributes(change: 10, benchmark: 10, beat: 0)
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

    it "puts the asset bought most often first and leaves other rounds out" do
      other = create(:stock, symbol: "NET")
      [stock, other].each { |asset| close(asset, 0 => 50, 3 => 55) }
      buy(stock)
      2.times { buy(other) }
      3.times { buy(stock, in_round: create(:arena_round, started_on: monday, ends_on: monday + 6)) }

      expect(outcomes.map { |row| [row.asset_id, row.bought] }).to eq([[other.id, 2], [stock.id, 1]])
    end

    it "can keep to one asset" do
      buy(stock)
      buy(create(:stock, symbol: "NET"))

      expect(described_class.call(round_ids: [round.id], asset_id: stock.id).map(&:asset_id)).to eq([stock.id])
    end

    it "measures nothing past the newest close of the S&P 500, and still counts the purchase" do
      close(stock, 0 => 50, 3 => 55, 4 => 500, 5 => 600)
      buy(stock)
      buy(stock, day: 4)

      expect(outcomes.sole).to have_attributes(bought: 2, measured: 1, change: 10, benchmark: 10)
    end
  end

  it "ends a finished round on the day the Arena valued it, the session after its last day" do
    close(spy, 4 => 100, 7 => 101, 8 => 200)
    close(stock, 4 => 50, 7 => 55, 8 => 500)
    buy(stock, day: 5)
    round.update!(status: "settled")
    create(:arena_snapshot, round: round, date: monday + 5)
    create(:arena_snapshot, round: round, date: monday + 7)

    expect(outcomes.sole).to have_attributes(measured: 1, change: 10, benchmark: 1)
  end

  it "has nothing to say without rounds, or without a close of the S&P 500" do
    close(stock, 0 => 50, 3 => 55)
    buy(stock)

    expect(outcomes).to eq([])
    close(spy, 0 => 100)
    expect(described_class.call(round_ids: [])).to eq([])
  end
end
