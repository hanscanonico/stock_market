# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::UpcomingTradesService do
  include_context "with live quotes"
  include_context "with signals of the day"

  let(:refreshed) { [] }

  before do
    travel_to(Time.utc(2026, 12, 23, 20, 33))
    allow(RefreshLiveQuotesJob).to receive(:perform_now) { |symbols| refreshed.concat(symbols) }
    create(:arena_follow, example_key: "breakout")
  end

  def quote(price, closes_at: Time.utc(2026, 12, 23, 21), **)
    publish(live_quote("SPY", price: price, previous_close: 99.0, closes_at: closes_at, **))
  end

  it "gives the tests that would trade at the close, with the price that says so", :aggregate_failures do
    quote(120.0)
    trades = described_class.call

    expect(trades.keys).to contain_exactly(%w[breakout SPY], %w[rsi_30_70 SPY])
    expect(trades.values.map(&:price)).to all(eq(120.0))
  end

  it "gives none at a price that changes nothing" do
    quote(101.0)

    expect(described_class.call).to be_empty
  end

  it "waits for the last half hour of the session" do
    quote(120.0, closes_at: Time.utc(2026, 12, 23, 22))

    expect(described_class.call).to be_empty
  end

  it "says nothing once the close is past, even at a price from before" do
    quote(120.0, closes_at: Time.utc(2026, 12, 23, 20, 30), at: Time.utc(2026, 12, 23, 20, 29))

    expect(described_class.call).to be_empty
  end

  it "covers bitcoin in the last half hour of its day", :aggregate_failures do
    steady_stock("BTC-USD")
    store("breakout", "BTC-USD")
    create(:arena_follow, example_key: "breakout", example_symbol: "BTC-USD")
    travel_to(Time.utc(2026, 12, 23, 23, 33))
    publish(live_quote("BTC-USD", price: 120.0, previous_close: 99.0, zone: "UTC", closes_at: Time.utc(2026, 12, 24)))
    trades = described_class.call

    expect(trades.keys).to eq([%w[breakout BTC-USD]])
    expect(trades.values.sole.date).to eq(Date.new(2026, 12, 23))
  end

  it "leaves out a coin whose close of the day before is still missing" do
    steady_stock("BTC-USD", type: :crypto)
    store("breakout", "BTC-USD")
    create(:arena_follow, example_key: "breakout", example_symbol: "BTC-USD")
    travel_to(Time.utc(2026, 12, 24, 23, 33))
    publish(live_quote("BTC-USD", price: 80.0, previous_close: 120.0, zone: "UTC", closes_at: Time.utc(2026, 12, 25)))

    expect(described_class.call).to be_empty
  end

  it "leaves out a test that hasn't run on the last close" do
    Arena::Backtest.find_by(example_key: "breakout").update!(data_through: last_close - 1)
    quote(120.0)

    expect(described_class.call.keys).to eq([%w[rsi_30_70 SPY]])
  end

  it "asks only for the prices of followed assets", :aggregate_failures do
    steady_stock("QQQ")
    described_class.call
    expect(refreshed).to eq(["SPY"])

    refreshed.clear
    Arena::Follow.delete_all
    expect(described_class.call).to be_empty
    expect(refreshed).to be_empty
  end
end
