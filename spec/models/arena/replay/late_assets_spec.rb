# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Replay::LateAssets do
  let(:first_day) { Date.new(2025, 3, 3) } # a Monday
  let(:last_day) { Date.new(2025, 6, 30) }

  def fund(symbol, from:)
    days = (from..(last_day + 7)).select(&:on_weekday?)
    seed_asset_values(create(:etf, symbol: symbol), days) { |_day, i| { close: 100 + i, volume: 1_000 + i } }
  end

  def replay(strategy_key, **config)
    config = Arena::StrategyRegistry.config_for(strategy_key, config.deep_stringify_keys)
    agent = Arena::Agent.new(strategy_key: strategy_key, horizon: "continuous", config: config)
    Arena::ReplayService.call(agent: agent, starts_on: first_day, ends_on: last_day)
  end

  def average(period, comparator)
    { indicator_kind: "sma", period: period, output: "value", comparator: comparator, threshold: 1 }
  end

  def buying_above_its_average(**scope)
    replay("custom_rules", buy: [average(20, "is_above")], top_n: 5, **scope)
  end

  before { fund("OLD", from: first_day - 90) }

  it "gives the day from which a rotation could compare each asset, or fall back on it" do
    fund("YOUNG", from: Date.new(2025, 2, 17))
    fund("BONDS", from: Date.new(2025, 3, 10))
    fund("NEXT", from: last_day + 1)

    expect(replay("rotation", symbols: %w[NEXT OLD YOUNG], top_n: 1, months: 1, refuge: "BONDS").late_assets)
      .to eq([["BONDS", Date.new(2025, 3, 11)], ["YOUNG", Date.new(2025, 3, 17)], ["NEXT", nil]])
  end

  it "gives the day from which it had an asset for each place, whatever it falls back on", :aggregate_failures do
    fund("YOUNG", from: Date.new(2025, 2, 17))
    fund("BONDS", from: Date.new(2025, 3, 10))
    fund("NEXT", from: last_day + 1)
    ready_on = ->(places) { replay("rotation", symbols: %w[NEXT OLD YOUNG], top_n: places, months: 1, refuge: "BONDS").ready_on }

    expect([1, 2, 3].map(&ready_on)).to eq([first_day, Date.new(2025, 3, 17), nil])
    expect(buying_above_its_average(symbols: %w[OLD YOUNG]).ready_on).to eq(Date.new(2025, 3, 14))
    expect(buying_above_its_average(category: "etf").ready_on).to be_nil
  end

  it "takes an asset both listed and fallen back on from its first prices, though it can't fill a place by itself yet", :aggregate_failures do
    fund("BONDS", from: Date.new(2025, 3, 10))
    runs = [1, 2].map { |places| replay("rotation", symbols: %w[BONDS OLD], top_n: places, months: 1, refuge: "BONDS") }

    expect(runs.map(&:late_assets)).to all(eq([["BONDS", Date.new(2025, 3, 11)]]))
    expect(runs.map(&:ready_on)).to eq([first_day, Date.new(2025, 4, 10)])
    expect(runs.last.rounds.sole.trades.find { |trade| trade.symbol == "BONDS" }.executed_on).to be >= Date.new(2025, 4, 10)
  end

  it "gives the day from which each buy rule can be told, which is the day it can be bought", :aggregate_failures do
    fund("YOUNG", from: Date.new(2025, 3, 10))
    run = buying_above_its_average(symbols: %w[OLD YOUNG])
    twentieth_close = Date.new(2025, 4, 4)

    expect(run.late_assets).to eq([["YOUNG", twentieth_close]])
    expect(run.rounds.sole.trades.find { |trade| trade.symbol == "YOUNG" }.executed_on).to eq(twentieth_close)
  end

  it "waits for the slowest rule that buys, and for none that sells" do
    fund("YOUNG", from: Date.new(2025, 3, 10))
    rules = { buy: [average(5, "is_above"), average(20, "is_above")], sell: [average(50, "is_below")] }

    expect(replay("custom_rules", symbols: %w[OLD YOUNG], top_n: 5, **rules).late_assets).to eq([["YOUNG", Date.new(2025, 4, 4)]])
  end

  it "waits for a price of that day, though coins keep the test going at the weekend" do
    fund("YOUNG", from: Date.new(2025, 3, 6)) # a month later is a Sunday
    seed_asset_values(create(:crypto, symbol: "COIN"), ((first_day - 90)..last_day).to_a) { |_day, i| { close: 100 + i, volume: 1_000 + i } }

    expect(replay("rotation", symbols: %w[COIN OLD YOUNG], top_n: 1, months: 1).late_assets).to eq([["YOUNG", Date.new(2025, 4, 7)]])
  end

  it "says nothing of a whole category, nor of a mix, which waits for all its parts", :aggregate_failures do
    fund("YOUNG", from: Date.new(2025, 3, 10))

    expect(buying_above_its_average(category: "etf").late_assets).to be_empty
    expect(replay("fixed_mix", **mix_config("year", "OLD" => 100).symbolize_keys).late_assets).to be_empty
  end
end
