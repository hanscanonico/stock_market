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
    it "excludes the position from the total and logs a warning" do
      usd = create(:stock, symbol: "USDX2", currency: "USD")
      create(:stock_value, asset: usd, date: Date.current, base_price: 100)
      exotic = create(:stock, symbol: "EXOT", currency: "XYZ")
      create(:stock_value, asset: exotic, date: Date.current, base_price: 50)

      round = create(:arena_round, cash_balance: 0)
      create(:arena_position, round: round, asset: usd, shares: 2)    # 200 USD
      create(:arena_position, round: round, asset: exotic, shares: 3) # excluded — no XYZ->USD rate

      allow(Rails.logger).to receive(:warn)
      expect(Rails.logger).to receive(:warn).with(/Arena::ValuationService.*no FX rate for XYZ->USD/)
      expect(described_class.call(round: round, on: Date.current)).to eq(200)
    end
  end
end
