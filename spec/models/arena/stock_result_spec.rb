# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StockResult do
  let(:newest) { Date.new(2026, 12, 21) }

  def store(symbol, **)
    Arena::StockResult.strategies.each { |key| create(:arena_stock_result, example_key: key, example_symbol: symbol, month_end_values: [1], **) }
  end

  def add_stock(symbol, first: Date.new(2015, 12, 1), last: newest, **)
    asset = create(:stock, symbol: symbol, **)
    [first, last - 1, last].each { |date| create(:stock_value, asset: asset, date: date) }
    asset
  end

  before { allow(Arena::UniverseService).to receive(:newest_price_date).and_return(newest) }

  it "tests the dollar stocks that have eleven years of prices and still trade", :aggregate_failures do
    add_stock("KO")
    add_stock("NEWCO", first: Date.new(2016, 1, 4))
    add_stock("GONE", last: newest - 30)
    add_stock("MC.PA", currency: "EUR")
    seeded = create(:etf, symbol: "SPY")
    [Date.new(2015, 12, 1), newest].each { |date| create(:stock_value, asset: seeded, date: date) }

    expect(described_class.window).to eq(Date.new(2016, 12, 21)..newest)
    expect(described_class.stocks.pluck(:symbol)).to eq(["KO"])
  end

  it "leaves out a company bought for cash, and one whose quotes outlive its prices", :aggregate_failures do
    add_stock("KO")
    add_stock("MKTX")
    add_stock("GONE", last: newest - 8).update_columns(current_price_date: newest)

    expect(described_class.stocks.pluck(:symbol)).to eq(["KO"])
  end

  it "renews a stock after a week, and one that lacks a strategy", :aggregate_failures do
    %w[KO PEP MCD].each { |symbol| add_stock(symbol) }
    store("KO", created_at: 5.days.ago)
    store("PEP", created_at: 7.days.ago)
    store("MCD", created_at: 1.day.ago)
    expect(described_class.due_symbols).to eq(["PEP"])

    described_class.find_by(example_symbol: "MCD", example_key: "breakout").destroy!
    expect(described_class.due_symbols).to eq(%w[PEP MCD])
  end

  it "renews at once a stock whose results lack the values of their chart" do
    %w[KO PEP].each { |symbol| add_stock(symbol) }
    store("KO")
    store("PEP", month_end_values: [])

    expect(described_class.due_symbols).to eq(["PEP"])
  end

  it "waits for most of the stocks, and leaves out a stock without every strategy", :aggregate_failures do
    %w[KO PEP MCD PG].each { |symbol| add_stock(symbol) }
    %w[KO PEP].each { |symbol| store(symbol) }
    expect(described_class.tests).to be_empty

    store("MCD")
    expect(described_class.tests.distinct.pluck(:example_symbol)).to match_array(%w[KO PEP MCD])

    described_class.find_by(example_symbol: "MCD", example_key: "breakout").destroy!
    expect(described_class.tests).to be_empty
  end

  it "leaves out a stock whose tests stopped weeks before the others" do
    %w[KO PEP MCD PG].each { |symbol| add_stock(symbol) }
    %w[KO PEP MCD].each { |symbol| store(symbol) }
    store("PG", data_through: newest - 15)

    expect(described_class.tests.distinct.pluck(:example_symbol)).to match_array(%w[KO PEP MCD])
  end

  it "fell less with a worst drop smaller by a hundredth of a percent, as the pages show it" do
    results = [-30.03, -30.04, -30.05].map { |drop| build(:arena_stock_result, max_drawdown_pct: drop, holding_max_drawdown_pct: -30.04) }

    expect(results.map(&:fell_less?)).to eq([true, false, false])
  end

  it "dates the values it is drawn from at the end of each month, and the last at the end of the test", :aggregate_failures do
    result = build_stubbed(:arena_stock_result, starts_on: Date.new(2026, 10, 14), data_through: Date.new(2026, 12, 21),
                                                month_end_values: [101, 102, 103], holding_month_end_values: [99, 98, 97])

    expect(result.equity).to eq([["2026-10-31", 101], ["2026-11-30", 102], ["2026-12-21", 103]])
    expect(result.benchmark).to eq([["2026-10-31", 99], ["2026-11-30", 98], ["2026-12-21", 97]])
  end

  it "has no value for a month whose only day of the test had no session" do
    result = build_stubbed(:arena_stock_result, starts_on: Date.new(2026, 10, 31), data_through: Date.new(2026, 12, 31), month_end_values: [101, 102])

    expect(result.equity).to eq([["2026-11-30", 101], ["2026-12-31", 102]])
  end

  it "has nothing to test without prices", :aggregate_failures do
    allow(Arena::UniverseService).to receive(:newest_price_date).and_return(nil)

    expect(described_class.due_symbols).to be_empty
    expect(described_class.tests).to be_empty
  end
end
