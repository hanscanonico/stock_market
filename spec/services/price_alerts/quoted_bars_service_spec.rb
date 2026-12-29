# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlerts::QuotedBarsService do
  let(:days) { NewYorkSession.trading_days(Date.new(2026, 11, 9)..Date.new(2026, 11, 13)) }

  def bars(stored, sessions: stored.size)
    stock = create(:stock)
    seed_asset_values(stock, days.first(stored.size)) { |_, i| stored[i] }
    described_class.call(asset: stock, sessions: sessions)
  end

  it "undoes what a dividend took off all the prices of the days before it" do
    stored = [0, 0, 1].map { |paid| { open: 99, close: 99, low: 49.5, high: 198, dividends: paid } }

    expect(bars(stored)).to eq([[days[0], 50, 200, 100], [days[1], 50, 200, 100], [days[2], 49.5, 198, 99]])
  end

  it "undoes several, each from the price of its time" do
    stored = [0, 1, 0, 3].map { |paid| { open: 96, close: 96, dividends: paid } }

    expect(bars(stored).map(&:last)).to eq([100, 99, 99, 96])
  end

  it "gives the very prices of the time, which those stored are too short for" do
    low, high, close = %w[55.58 56.805 56.41].map(&:to_d)
    stored = [low, high, close].map { |price| Assets::PriceType.round(price * (1 - (BigDecimal("0.35") / close))) }
    before = { low: stored[0], high: stored[1], close: stored[2], open: stored[2] }

    expect(bars([before, { close: 56.1, dividends: 0.35 }]).first.drop(1)).to eq([low, high, close])
  end

  it "leaves the other prices as they are stored" do
    expect(bars([{ close: 1.2345, open: 1.2345, low: 1.2345, high: 1.2345 }]).first.drop(1)).to eq([1.2345.to_d] * 3)
  end

  it "keeps to the last sessions, from the oldest" do
    expect(bars([{ close: 101 }, { close: 102 }, { close: 103, dividends: nil }], sessions: 2).map(&:last)).to eq([102, 103])
  end
end
