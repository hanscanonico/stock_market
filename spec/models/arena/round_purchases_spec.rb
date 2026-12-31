# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RoundPurchases do
  let(:monday) { Date.new(2026, 11, 30) }
  let(:settle_on) { monday + 4 }
  let(:round) { create(:arena_round, started_on: monday, ends_on: monday + 3, cash_balance: 100_000) }
  let(:ledger) { Arena::RoundLedger.new(round) }

  def store(asset, closes)
    closes.each { |date, close| create(:stock_value, asset: asset, date: date, base_price: close) }
  end

  def buy(asset, shares, price, fee: 10, on: monday)
    ledger.buy(asset, shares: shares, price: price, usd_price: price, cost: (shares * price) + fee, fee: fee,
                      weight: 0.25, on: on, priced_on: on)
  end

  def sell(asset, shares, price, fee: 10, on: monday + 2)
    position = round.positions.status_open.find_by!(asset: asset)
    ledger.sell(position, shares: shares, price: price, proceeds: (shares * price) - fee, fee: fee, on: on)
  end

  def purchases = described_class.of([round.reload]).fetch(round)

  def result_of(symbol) = purchases.purchases.find { |purchase| purchase.asset.symbol == symbol }.result

  context "with a split, a partial sale, a cash takeover and a sale bought back" do
    let(:split) { create(:stock, symbol: "SPLT") }
    let(:partial) { create(:stock, symbol: "HALF") }
    let(:taken) { create(:stock, symbol: "GONE") }
    let(:again) { create(:stock, symbol: "BACK") }

    before do
      store(split, ((monday - 10)..settle_on).index_with(50))
      store(partial, ((monday - 10)..settle_on).index_with(20))
      store(again, ((monday - 10)..(monday + 1)).index_with(10).merge(((monday + 2)..settle_on).index_with(11)))
      buy(split, 200, 50)
      buy(partial, 1_000, 20)
      buy(taken, 400, 25)
      buy(again, 1_000, 10)
      sell(partial, 400, 22)
      sell(taken, 400, 29, fee: 0)
      sell(again, 1_000, 9, on: monday + 1)
      buy(again, 500, 11, on: monday + 2)
      Assets::Value.where(asset: split).update_all("close = close / 2")
      Assets::Value.where(asset: split, date: settle_on).update_all(close: 30)
      Arena::RoundSettlementService.call(round: round, settle_on: settle_on)
    end

    it "adds up to the round's result, what it still held included", :aggregate_failures do
      expect(round.reload.final_value).to eq(100_000 + purchases.result)
      expect(purchases.result.round(2)).to eq((round.final_value - round.starting_cash).round(2))
      expect(purchases.names_bought).to eq(4)
    end

    it "values each purchase at what its sales brought in and what was left was worth, less its cost", :aggregate_failures do
      expect(result_of("SPLT")).to eq((400 * 30) - 10_010)
      expect(result_of("HALF")).to eq((400 * 22) - 10 + (600 * 20) - 20_010)
      expect(result_of("GONE")).to eq((400 * 29) - 10_010)
      expect(result_of("BACK")).to eq((1_000 * 9) - 10 + (500 * 11) - 10_010 - 5_510)
      expect(purchases.best).to have_attributes(asset: split, held: true, spent: 10_010, fees: 10, first_bought_on: monday)
      expect(purchases.worst.asset).to eq(again)
    end

    it "takes the best purchase out of the return as if its money had stayed in cash" do
      expect(purchases.return_without_best_pct).to eq(round.return_pct_at(round.final_value - 1_990))
    end
  end

  it "has no return without its best purchase if even that one lost money" do
    stock = create(:stock, symbol: "DOWN")
    store(stock, ((monday - 10)..settle_on).index_with(10).merge(settle_on => 8))
    buy(stock, 1_000, 10)
    Arena::RoundSettlementService.call(round: round, settle_on: settle_on)

    expect(purchases).to have_attributes(return_without_best_pct: nil, costs_pct: BigDecimal("0.01"))
  end

  it "leaves out a round whose holdings have no settled value yet, and one still open" do
    settled = create(:arena_round, :settled)
    create(:arena_trade, round: settled)
    create(:arena_position, round: settled, settled_usd_value: nil)

    expect(described_class.of([settled, round])).to be_empty
  end
end
