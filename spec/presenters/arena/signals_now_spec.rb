# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SignalsNow do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"
  include_context "with signals of the day"

  def now = Arena::SignalsPage.build.now
  def keys(positions) = positions.transform_values { |on_it| on_it.map { |position| position.result.example_key } }

  it "buys for a test in cash and sells for one that holds, each by its own rules", :aggregate_failures do
    price_of("SPY", 120.0)

    expect(keys(now.buying)).to eq("SPY" => %w[breakout])
    expect(keys(now.selling)).to eq("SPY" => %w[rsi_30_70])
  end

  it "trades nothing at a price that changes no rule", :aggregate_failures do
    price_of("SPY", 101.0)

    expect(now.checked.size).to eq(2)
    expect(now.trades).to be_empty
  end

  it "neither buys again nor sells what it doesn't hold" do
    Arena::Backtest.find_by(example_key: "rsi_30_70").destroy!
    store("rsi_30_70", "SPY")
    store("ema_9_21", "SPY", { "2026-12-01" => "buy" })
    price_of("SPY", 120.0)

    expect(now.trades.map { |position| position.result.example_key }).to eq(%w[breakout])
  end

  it "sells without a sell rule once the buy rule ends" do
    store("ema_9_21", "SPY", { "2026-12-01" => "buy" })
    price_of("SPY", 80.0)

    expect(keys(now.selling)).to eq("SPY" => %w[ema_9_21])
  end

  it "names a strategy that waits for the day's high and low", :aggregate_failures do
    store("supertrend", "SPY", { "2026-12-01" => "buy" })
    price_of("SPY", 50.0)

    expect(now.checked.map { |position| position.result.example_key }).to match_array(%w[breakout rsi_30_70])
    expect(now.waiting.map(&:key)).to eq(%w[supertrend])
  end

  it "reads the day's high and low once they are there", :aggregate_failures do
    store("supertrend", "SPY", { "2026-12-01" => "buy" })
    price_of("SPY", 50.0, low: 49.0, high: 101.0)

    expect(keys(now.selling)["SPY"]).to include("supertrend")
    expect(now.waiting).to be_empty
  end

  it "leaves out an asset without a price of the day" do
    steady_stock("QQQ")
    store("breakout", "QQQ")
    price_of("SPY", 120.0)

    expect(now.checked.map(&:example_symbol).uniq).to eq(%w[SPY])
  end

  context "with the next close stored before the tests ran again" do
    # In the morning, the import comes hours before the tests.
    before do
      travel_to(Time.utc(2026, 12, 24, 6))
      close_at(150.0, on: last_close + 1)
      store("supertrend", "SPY")
    end

    def close_at(price, on:)
      spy = Asset.find_by_symbol("SPY")
      create(:stock_value, asset: spy, date: on, open: 100.0, high: price, low: 99.0, close: price)
      spy.refresh_price_cache!
    end

    it "gives the trades that they are about to make, high and low included", :aggregate_failures do
      expect(keys(now.buying)).to eq("SPY" => %w[breakout supertrend])
      expect(keys(now.selling)).to eq("SPY" => %w[rsi_30_70])
      expect(now.waiting).to be_empty
    end

    it "keeps to that close with a newer price at hand" do
      publish(live_quote("SPY", price: 60.0, previous_close: 150.0, at: Time.utc(2026, 12, 24, 17)))

      expect(keys(now.selling)).to eq("SPY" => %w[rsi_30_70])
    end

    it "can't say after two closes, as a test may have traded at the first" do
      close_at(151.0, on: last_close + 2)

      expect(now.checked).to be_empty
    end
  end

  context "with a coin whose last close isn't stored yet" do
    before do
      steady_stock("BTC-USD", type: :crypto)
      Arena::Backtest.where(example_symbol: "SPY").destroy_all
      %w[breakout supertrend].each { |key| store(key, "BTC-USD") }
      travel_to(Time.utc(2026, 12, 24, 4))
    end

    def answer_at(price, close_before:)
      publish(live_quote("BTC-USD", price: price, previous_close: close_before, zone: "UTC", low: 90.0, high: 130.0))
      now.answer
    end

    it "answers for that close, at which the tests trade next, and not for the newer price", :aggregate_failures do
      expect(answer_at(80.0, close_before: 120.0)).to have_attributes(doing: "buy", price: 120, closed_on: Date.new(2026, 12, 23))
      expect(answer_at(120.0, close_before: 101.0)).to have_attributes(doing: "wait", price: 101)
      expect(now.waiting.map(&:key)).to eq(%w[supertrend])
    end
  end

  it "is awaited until each asset has a quote or can't have one", :aggregate_failures do
    expect(now).to be_awaited
    expect(now.stale_symbols).to eq(%w[SPY])

    LiveQuotes::Board.pause(15.minutes)
    expect(now).not_to be_awaited
  end

  it "doesn't exist with current prices switched off" do
    Flipper.disable(:live_quotes)

    expect(now).to be_nil
  end
end
