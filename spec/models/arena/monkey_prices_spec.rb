# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::MonkeyPrices do
  let(:monday) { Date.new(2026, 12, 7) }
  let(:fx) { Arena::Replay::FxRates.new(%w[USD EUR], ends_on: monday + 7) }

  def bars(asset, closes, volume: 1_000)
    closes.each do |day, close|
      create(:stock_value, asset: asset, date: monday + day, base_price: close, low: close, high: close, volume: volume)
    end
  end

  def prices(assets, days) = described_class.new(assets, days: days.map { |day| monday + day }, fx_rates: fx)

  it "carries the last close over the days without one, as a position is" do
    stock = create(:stock)
    bars(stock, { -3 => 90, 0 => 100, 4 => 104 })

    expect([0, 1, 5, 6].map { |day| prices([stock], [0, 1, 5, 6]).on(monday + day)[stock.id] }).to eq([100, 100, 104, 104])
  end

  it "carries a close over a round longer than the bars it reads before" do
    stock = create(:stock)
    bars(stock, { 0 => 100 })

    expect(prices([stock], [0, 40]).on(monday + 40)[stock.id]).to eq(100)
  end

  it "has no price for an asset before its first close" do
    stock = create(:stock)
    bars(stock, { 2 => 50, 3 => 51 })

    expect(prices([stock], [0, 3]).on(monday)).to be_empty
  end

  it "reads a jump of more than ten times as the close before it, as Arena::Quotes does" do
    stock = create(:stock)
    bars(stock, { -2 => 10, -1 => 10, 0 => 10, 1 => 500 })

    expect(prices([stock], [0, 1]).on(monday + 1)[stock.id]).to eq(10)
  end

  it "judges a close by the two bars before it, as Arena::Quotes does", :aggregate_failures do
    stock = create(:stock)
    bars(stock, { -1 => 10, 0 => 500, 1 => 11 })

    expect(prices([stock], [0, 1]).on(monday)[stock.id]).to eq(10)
    expect(prices([stock], [0, 1]).on(monday + 1)[stock.id]).to eq(11)
  end

  it "reads a share's move with nothing traded as the close before it" do
    share = create(:stock)
    bars(share, { -1 => 20, 0 => 20 })
    bars(share, { 1 => 26 }, volume: 0)

    expect(prices([share], [1]).on(monday + 1)[share.id]).to eq(20)
  end

  it "turns a close into dollars at the rate of the day" do
    stock = create(:stock, currency: "EUR")
    pair = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    bars(stock, { 0 => 100, 1 => 100 })
    bars(pair, { 0 => 1.1, 1 => 1.2 })

    expect([0, 1].map { |day| prices([stock], [0, 1]).on(monday + day)[stock.id].round(6) }).to eq([110.0, 120.0])
  end

  it "is worth a recorded cash takeover's price from its closing" do
    stock = create(:stock, symbol: "GONE")
    stub_const("AssetTakeover::REGISTRY", { "GONE" => AssetTakeover.new(symbol: "GONE", closed_on: monday + 2, cash_per_share: 42) })
    bars(stock, { 0 => 30, 1 => 31 })

    expect([1, 2, 3].map { |day| prices([stock], [1, 2, 3]).on(monday + day)[stock.id] }).to eq([31, 42, 42])
  end
end
