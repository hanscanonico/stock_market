# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::StockStrategyTests do
  let(:asset) { create(:stock, symbol: "KO", name: "Coca-Cola") }
  let(:tests) { Assets::StrategyTests.for(asset) }

  def store(**finals)
    Arena::StockResult.strategies.each do |key|
      create(:arena_stock_result, example_key: key, final_value: finals.fetch(key.to_sym, 150_000))
    end
  end

  it "ranks the week's strategies with simply holding, best first", :aggregate_failures do
    store(breakout: 250_000, golden_cross: 90_000)

    expect(tests.rows.size).to eq(Arena::StockResult.strategies.size + 1)
    expect(tests.rows.first(2).map(&:name)).to eq(["Breakout", "Simply holding"])
    expect(tests.rows.last).to have_attributes(name: "Golden cross", value: 90_000, drop: -20,
                                               path_params: { slug: "golden-cross" })
    expect(tests.rows.second).to have_attributes(value: 200_000, drop: -30, path_params: nil)
    expect(tests.tally).to eq("1 of the #{Arena::StockResult.strategies.size} beat simply holding.")
  end

  it "opens on simply holding and the three best, wherever holding ranks", :aggregate_failures do
    store(breakout: 250_000, golden_cross: 240_000, "200_day_average": 230_000, macd_crossover: 220_000)

    expect(tests.shown_rows.map(&:name)).to eq(["Breakout", "Golden cross", "200-day average", "Simply holding"])
    expect(tests.shown_rows.first.rule).to start_with("Buy KO when the price breaks above its usual range.")
    expect(tests.folded_rows.first.name).to eq("MACD crossover")
    expect(tests.shown_rows.size + tests.folded_rows.size).to eq(tests.rows.size)
  end

  it "gives the days of the tests and the stock's name", :aggregate_failures do
    store

    expect(tests.title).to eq("Trading strategies tested on Coca-Cola")
    expect([tests.starts_on, tests.ends_on]).to eq([Date.new(2016, 12, 21), Date.new(2026, 12, 21)])
  end

  it "does not count a strategy that made the same to the dollar" do
    store(breakout: 200_000.4)

    expect(tests.tally).to eq("None of the #{Arena::StockResult.strategies.size} beat simply holding.")
  end

  it "waits for every strategy" do
    store
    Arena::StockResult.find_by!(example_key: "breakout").destroy!

    expect(tests).to be_nil
  end

  it "drops results far behind the newest ones" do
    store
    create(:arena_stock_result, example_symbol: "PEP", data_through: Date.new(2027, 1, 20))

    expect(tests).to be_nil
  end

  it "leaves an asset with its own test pages to them" do
    Arena::StockResult.strategies.each { |key| create(:arena_stock_result, example_key: key, example_symbol: "AAPL") }

    expect(Assets::StrategyTests.for(create(:stock, symbol: "AAPL"))).to be_nil
  end
end
