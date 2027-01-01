# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::KeptValueService do
  let(:settle_on) { Date.new(2026, 12, 28) }
  let(:first_day) { settle_on - 4 }
  let(:later_day) { settle_on - 2 }
  let(:kept) { create(:stock, symbol: "KEPT") }
  let(:swapped) { create(:stock, symbol: "SWAP") }
  let(:newcomer) { create(:stock, symbol: "NEW") }

  def bars(asset, prices)
    prices.each { |date, price| create(:stock_value, asset: asset, date: date, base_price: price) }
  end

  def a_round
    create(:arena_round, started_on: first_day, ends_on: settle_on - 1, starting_cash: 10_000,
                         cash_balance: 10_000)
  end

  def buy(round, asset, shares, price, on:, holding: nil)
    Arena::RoundLedger.new(round).buy(asset, shares: shares, price: price, usd_price: price, cost: (shares * price) + 5,
                                             fee: 5, weight: 0.5, on: on, priced_on: on, holding: holding)
  end

  def top_up(round, asset, shares, price, on:)
    holding = Arena::HoldingsService.call(round: round).find { |held| held.asset == asset }
    buy(round, asset, shares, price, on: on, holding: holding)
  end

  def sell(round, asset, shares, price, on:, fee: 5)
    position = Arena::HoldingsService.call(round: round).find { |held| held.asset == asset }
    Arena::RoundLedger.new(round).sell(position, shares: shares, price: price, proceeds: (shares * price) - fee,
                                                 fee: fee, on: on)
  end

  def settle(round)
    Arena::RoundSettlementService.call(round: round, settle_on: settle_on)
    round.reload
  end

  def first_purchases(round)
    buy(round, kept, 40, 100, on: first_day)
    buy(round, swapped, 50, 100, on: first_day)
    round
  end

  # The same first day, and nothing after it.
  def left_alone = settle(first_purchases(a_round))

  before do
    bars(kept, first_day => 100, later_day => 105, settle_on => 110)
    bars(swapped, first_day => 100, later_day => 90, settle_on => 120)
    bars(newcomer, first_day => 50, later_day => 50, settle_on => 40)
  end

  it "gives a round whose first day is all it traded its own final value, to the cent" do
    round = left_alone

    described_class.call(round: round)

    expect(round.reload.kept_value).to eq(round.final_value)
  end

  it "values what the first day held at the closes that settled the round, with that day's costs only" do
    round = first_purchases(a_round)
    sell(round, swapped, 50, 90, on: later_day)
    buy(round, newcomer, 80, 50, on: later_day)
    settle(round)

    described_class.call(round: round)

    expect(round.reload.kept_value).to eq(left_alone.final_value)
    expect(round.kept_value).to eq(10_000 - 9_010 + (40 * 110) + (50 * 120))
  end

  it "values a holding sold in part at the price settlement gave what was left of it" do
    round = first_purchases(a_round)
    sell(round, kept, 10, 105, on: later_day)
    settle(round)

    described_class.call(round: round)

    expect(round.reload.kept_value).to eq(left_alone.final_value)
  end

  it "values a holding sold in part at what settlement gave the rest of it, not at the stored close" do
    round = first_purchases(a_round)
    sell(round, kept, 10, 105, on: later_day)
    settle(round)
    round.positions.find_by!(asset: kept).update_columns(settled_usd_value: 30 * 115)
    round.update_columns(final_value: round.final_value + (30 * 5))

    described_class.call(round: round)

    expect(round.reload.kept_value).to eq(10_000 - 9_010 + (40 * 115) + (50 * 120))
  end

  it "carries a first purchase sold later and without a close at its price of purchase" do
    round = first_purchases(a_round)
    sell(round, swapped, 50, 90, on: later_day)
    settle(round)
    swapped.asset_values.where(date: later_day..).delete_all
    swapped.asset_values.update_all(close: 0)

    described_class.call(round: round)

    expect(round.reload.kept_value).to eq(10_000 - 9_010 + (40 * 110) + (50 * 100))
  end

  context "with a first purchase in euros sold later" do
    let(:euro) { create(:stock, symbol: "EURO", currency: "EUR") }

    def played(rate)
      round = a_round
      Arena::RoundLedger.new(round).buy(euro, shares: 50, price: 100, usd_price: 100 * rate, cost: (5_000 * rate) + 5,
                                              fee: 5, weight: 0.5, on: first_day, priced_on: first_day)
      sell(round, euro, 50, 90 * rate, on: later_day).then { round.trades.last.update_columns(price: 90) }
      settle(round)
      described_class.call(round: round)
      round.reload.kept_value
    end

    before do
      bars(euro, first_day => 100, later_day => 90, settle_on => 120)
      fx = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
      [first_day, later_day, settle_on].each { |date| create(:stock_value, asset: fx, date: date, open: 1.2, close: 1.2, low: 1.1, high: 1.3) }
    end

    it "converts it at the rate of the day that settled the round" do
      expect(played(1.1)).to eq(10_000 - 5_505 + (50 * 120 * 1.2))
    end

    context "when the round traded it as dollars, as pairs were before their currency was stored" do
      it "keeps it in dollars" do
        expect(played(1)).to eq(10_000 - 5_005 + (50 * 120))
      end
    end
  end

  it "restates a first purchase sold later as the round would have, after a split" do
    swapped.asset_values.delete_all
    bars(swapped, first_day => 50, later_day => 45, settle_on => 60)
    round = first_purchases(a_round)
    sell(round, swapped, 100, 45, on: later_day)
    settle(round)

    described_class.call(round: round)

    expect(round.reload.kept_value).to eq(left_alone.final_value)
  end

  context "with a first purchase topped up later" do
    it "values the first day's shares at the close they were bought at" do
      round = first_purchases(a_round)
      top_up(round, kept, 20, 105, on: later_day)
      settle(round)

      described_class.call(round: round)

      expect(round.reload.kept_value).to eq(left_alone.final_value)
      expect(round.kept_value).to eq(10_000 - 9_010 + (40 * 110) + (50 * 120))
    end

    it "restates them from that close after a split" do
      kept.asset_values.delete_all
      bars(kept, first_day => 50, later_day => 52.5, settle_on => 55)
      round = first_purchases(a_round)
      top_up(round, kept, 40, 52.5, on: later_day)
      settle(round)

      described_class.call(round: round)

      expect(round.reload.kept_value).to eq(left_alone.final_value)
      expect(round.kept_value).to eq(10_000 - 9_010 + (80 * 55) + (50 * 120))
    end
  end

  it "pays a first purchase bought out for cash the deal price, as the round would have" do
    stub_const("AssetTakeover::REGISTRY",
               { "SWAP" => AssetTakeover.new(symbol: "SWAP", closed_on: later_day, cash_per_share: 130.to_d) })
    round = first_purchases(a_round)
    sell(round, swapped, 50, 130, on: later_day, fee: 0)
    settle(round)

    described_class.call(round: round)

    expect(round.reload.kept_value).to eq(left_alone.final_value)
    expect(round.kept_value).to eq(round.final_value)
  end

  it "leaves without a value a round whose holdings have none" do
    round = left_alone
    round.positions.first.update_columns(settled_usd_value: nil)

    described_class.call(round: round)

    expect(round.reload.kept_value).to be_nil
  end

  describe ".due" do
    it "holds the settled rounds of listed agents that traded, have their holdings' values and no kept value yet" do
      due = left_alone
      valued = left_alone.tap { |round| round.update_columns(kept_value: 1) }
      unvalued = left_alone.tap { |round| round.positions.first.update_columns(settled_usd_value: nil) }
      untraded = create(:arena_round, :settled)
      private_agent = settle(first_purchases(create(:arena_round, agent: create(:arena_agent, :private_agent),
                                                                  started_on: first_day, ends_on: settle_on - 1)))
      open = first_purchases(a_round)

      expect(described_class.due).to contain_exactly(due)
      expect([valued, unvalued, untraded, private_agent, open]).to all(be_present)
    end
  end
end
