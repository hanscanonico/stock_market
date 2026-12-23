# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::HoldingsService do
  let(:monday) { Date.new(2026, 11, 30) }
  let(:round) { create(:arena_round, started_on: monday, ends_on: monday.end_of_month, cash_balance: 0) }
  let(:stock) { create(:stock, symbol: "NVDA") }

  def store(asset, closes)
    closes.each { |date, close| create(:stock_value, asset: asset, date: date, base_price: close) }
  end

  def hold(asset, price:, on: monday)
    create(:arena_position, round: round, asset: asset, shares: 10, entry_price: price, entry_usd_price: price,
                            entry_date: on)
  end

  def holding = described_class.call(round: round).sole

  def value_on(date) = Arena::ValuationService.call(round: round, on: date)

  it "leaves a holding alone while the close it was bought at stands" do
    store(stock, monday => 400, monday + 1 => 404)
    hold(stock, price: 400)

    expect(holding).to have_attributes(shares: 10, entry_price: 400, entry_usd_price: 400)
    expect(holding).not_to be_changed
  end

  context "with a four-for-one split since, which divides the stored closes before it" do
    before do
      store(stock, monday => 100, monday + 1 => 101)
      hold(stock, price: 400)
    end

    it "holds four times the shares at a quarter of the price", :aggregate_failures do
      expect(holding).to have_attributes(shares: 40, entry_price: 100, entry_usd_price: 100)
      expect(value_on(monday + 1)).to eq(4_040)
    end

    it "gives the same answer however often it is asked, as nothing is saved" do
      2.times { described_class.call(round: round) }

      expect(holding.shares).to eq(40)
      expect(round.positions.sole).to have_attributes(shares: 10, entry_price: 400)
    end

    it "sells every share it now holds" do
      Arena::RoundLedger.new(round).sell(holding, price: 101, proceeds: 4_040, fee: 0, on: monday + 1)

      expect(round.positions.sole).to have_attributes(status: "closed", shares: 40, entry_price: 100)
      expect(round.trades.sole).to have_attributes(side: "sell", shares: 40, cash_delta: 4_040)
    end
  end

  it "counts a dividend, which the stored closes before it are lowered by" do
    store(stock, monday => 98, monday + 1 => 98)
    hold(stock, price: 100)

    expect(value_on(monday + 1)).to be_within(0.01).of(1_000)
  end

  it "follows a close the source corrected, rather than keep a gain nobody made" do
    store(stock, monday => 154.4, monday + 1 => 154.4)
    hold(stock, price: 149.96)

    expect(value_on(monday + 1)).to be_within(0.01).of(1_499.6)
  end

  it "reads the last close before a purchase made on a weekend" do
    store(stock, monday - 3 => 50, monday => 52)
    hold(stock, price: 100, on: monday - 1)

    expect(holding.entry_price).to eq(50)
  end

  it "reads the session before for a purchase of the first weeks, which was made at its close" do
    early = Date.new(2026, 11, 12)
    store(stock, early - 1 => 80, early => 90)
    hold(stock, price: 160, on: early)

    expect(holding).to have_attributes(shares: 20, entry_price: 80)
  end

  it "leaves a coin alone, which never splits" do
    coin = create(:crypto, symbol: "BTC-USD")
    store(coin, monday => 47_000)
    hold(coin, price: 46_000)

    expect(holding.entry_price).to eq(46_000)
  end

  it "keeps the purchase as it was without a stored close that day" do
    store(stock, monday + 1 => 100)
    hold(stock, price: 400)

    expect(holding).to have_attributes(shares: 10, entry_price: 400)
  end
end
