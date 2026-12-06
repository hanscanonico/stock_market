# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ValuationService do
  it "normalizes a multi-currency basket to USD and adds uninvested cash" do
    usd = create(:stock, symbol: "USDX", currency: "USD")
    create(:stock_value, asset: usd, date: Date.current, base_price: 200)
    eur = create(:stock, symbol: "EURX", currency: "EUR")
    create(:stock_value, asset: eur, date: Date.current, base_price: 100)
    pair = create(:asset, symbol: "EURUSD=X", currency: "USD",
                          assetable: build(:assets_foreign_exchange, base_currency: "EUR", quote_currency: "USD"))
    create(:stock_value, asset: pair, date: Date.current, open: 1.1, high: 1.1, low: 1.1, close: 1.1)

    round = create(:arena_round, cash_balance: 50)
    create(:arena_position, round: round, asset: usd, shares: 5)   # 5 * 200 * 1.0  = 1000
    create(:arena_position, round: round, asset: eur, shares: 10)  # 10 * 100 * 1.1 = 1100

    expect(described_class.call(round: round, on: Date.current)).to eq(2150) # + 50 cash
  end

  it "converts at the FX rate of the valuation date, not today's" do
    past = Date.current - 30
    eur = create(:stock, symbol: "EURY", currency: "EUR")
    create(:stock_value, asset: eur, date: past, base_price: 100)
    pair = create(:asset, symbol: "EURUSD=X", currency: "USD",
                          assetable: build(:assets_foreign_exchange, base_currency: "EUR", quote_currency: "USD"))
    create(:stock_value, asset: pair, date: past, open: 1.5, high: 1.5, low: 1.5, close: 1.5)
    create(:stock_value, asset: pair, date: Date.current, open: 1.1, high: 1.1, low: 1.1, close: 1.1)
    round = create(:arena_round, cash_balance: 0)
    create(:arena_position, round: round, asset: eur, shares: 10)

    expect(described_class.call(round: round, on: past)).to eq(1500)
  end

  it "falls back to the last available close on a day with no price bar" do
    asset = create(:stock, symbol: "GAP", currency: "USD")
    create(:stock_value, asset: asset, date: Date.current - 2, base_price: 50)
    round = create(:arena_round, cash_balance: 0)
    create(:arena_position, round: round, asset: asset, shares: 10)

    expect(described_class.call(round: round, on: Date.current)).to eq(500)
  end

  context "with no FX rate for a position's currency" do
    it "carries the position at its USD entry price" do
      usd = create(:stock, symbol: "USDX2", currency: "USD")
      create(:stock_value, asset: usd, date: Date.current, base_price: 100)
      exotic = create(:stock, symbol: "EXOT", currency: "XYZ")
      create(:stock_value, asset: exotic, date: Date.current, base_price: 50)

      round = create(:arena_round, cash_balance: 0)
      create(:arena_position, round: round, asset: usd, shares: 2) # 200 USD
      create(:arena_position, round: round, asset: exotic, shares: 3, entry_price: 50, entry_usd_price: 7) # 21 USD

      expect(described_class.call(round: round, on: Date.current)).to eq(221)
    end
  end

  context "with a held asset that stopped quoting" do
    it "carries its last close" do
      asset = create(:stock, symbol: "GONE", currency: "USD")
      create(:stock_value, asset: asset, date: Date.current - 30, base_price: 40)
      round = create(:arena_round, cash_balance: 0)
      create(:arena_position, round: round, asset: asset, shares: 10, entry_price: 25)

      expect(described_class.call(round: round, on: Date.current)).to eq(400)
    end
  end

  context "with an implausible jump on the valuation date" do
    it "values the position at the previous close" do
      asset = create(:stock, symbol: "SPIKE", currency: "USD")
      create(:stock_value, asset: asset, date: Date.current - 1, base_price: 100)
      create(:stock_value, asset: asset, date: Date.current, base_price: 1_600)
      round = create(:arena_round, cash_balance: 0)
      create(:arena_position, round: round, asset: asset, shares: 10)

      expect(described_class.call(round: round, on: Date.current)).to eq(1_000)
    end
  end

  context "with the day after a one-day spike" do
    it "values the position at the day's close, not the spike" do
      asset = create(:stock, symbol: "BLIP", currency: "USD")
      [100, 2_000, 100].each_with_index do |close, i|
        create(:stock_value, asset: asset, date: Date.current - (2 - i), base_price: close)
      end
      round = create(:arena_round, cash_balance: 0)
      create(:arena_position, round: round, asset: asset, shares: 10)

      expect(described_class.call(round: round, on: Date.current)).to eq(1_000)
    end
  end

  context "with no bar on or before the valuation date" do
    it "carries the position at its USD entry price" do
      asset = create(:stock, symbol: "NOBAR", currency: "USD")
      create(:stock_value, asset: asset, date: Date.current, base_price: 90)
      round = create(:arena_round, cash_balance: 10)
      create(:arena_position, round: round, asset: asset, shares: 4, entry_price: 60)

      expect(described_class.call(round: round, on: Date.current - 1)).to eq(250)
    end
  end
end
