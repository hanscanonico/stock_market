# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A backtest of a fixed mix" do
  let(:from) { Date.new(2025, 1, 2) }
  let(:to) { Date.new(2026, 6, 30) }
  let(:days) { (from..to).select(&:on_weekday?) }

  # Stocks double over 2025 then lose half, while bonds don't move.
  before do
    turn = days.index { |day| day.year == 2026 }
    stocks = days.each_with_index.to_h { |day, i| [day, i < turn ? 100 * (2**(i / turn.to_f)) : 200 * (0.5**((i - turn) / (days.size - turn).to_f))] }
    seed_asset_values(create(:etf, symbol: "SPY"), [from - 1, *days]) { |day, i| { close: stocks.fetch(day, 100).round(4), volume: 1_000 + i } }
    seed_asset_values(create(:etf, symbol: "IEF"), [from - 1, *days]) { |_day, i| { close: 50, volume: 1_000 + i } }
  end

  def test_of(rebalance, percents = { "SPY" => 60, "IEF" => 40 }, horizon: "continuous", frictionless: true)
    config = Arena::StrategyRegistry.config_for(
      "fixed_mix", { "mix" => percents.map { |symbol, percent| { "symbol" => symbol, "percent" => percent } }, "rebalance" => rebalance },
      frictionless: frictionless
    )
    backtest = create(:arena_backtest, strategy_key: "fixed_mix", horizon: horizon, config: config, starts_on: from, ends_on: to)
    Arena::BacktestRecordingService.call(backtest: backtest, run: Arena::ReplayService.call(agent: backtest.agent, starts_on: from, ends_on: to))
    backtest.reload
  end

  it "stores the same mix left alone beside it, and what each came to", :aggregate_failures do
    backtest = test_of("year")
    page = Arena::BacktestPage.build(token: backtest.token, ability: Ability.new(nil))

    # Left alone: 120 + 40 at the turn, then 60 + 40. Brought back on January 1: 160 in all, of which 96 lose half.
    expect(page.untouched.final_value).to be_within(500).of(100_000)
    expect(backtest.final_value).to be_within(500).of(112_000)
    expect(page.untouched.max_drawdown).to be_within(0.5).of(-37.5)
    expect(page.max_drawdown).to be_within(0.5).of(-30)
    expect(backtest.untouched.map(&:first)).to eq(backtest.equity.map(&:first))
  end

  it "charges the mix left alone the costs of its purchase" do
    expect(test_of("year", frictionless: false).untouched.last.last).to be < test_of("year").untouched.last.last
  end

  it "has no equal split, no record of trades and no later starts, which say nothing of a mix", :aggregate_failures do
    backtest = test_of("month")

    expect(backtest).to have_attributes(even_split: [], even_split_size: nil, late_starts: [], trade_record: nil, random_dates: nil)
    expect(backtest.rounds.sole.trades_count).to be > 10
    expect(backtest.benchmark_symbol).to eq("SPY")
  end

  it "leaves the comparison out for a mix that nothing was done to", :aggregate_failures do
    expect(test_of("never").untouched).to be_empty
    expect(test_of("year", { "SPY" => 100 }).untouched).to be_empty
    expect(test_of("year", horizon: "year").untouched).to be_empty
  end

  it "compares a single asset beside cash too" do
    expect(test_of("year", { "SPY" => 60 }).untouched).to be_present
  end
end
