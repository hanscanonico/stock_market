# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A backtest of a rotation" do
  let(:from) { Date.new(2025, 1, 2) }
  let(:to) { Date.new(2025, 12, 31) }

  # One of the two funds rises while the other falls, and they swap at the end of June. Bonds don't move.
  before do
    days = ((from - 60)..to).select(&:on_weekday?)
    turn = days.index { |day| day.month == 7 }
    rising = ->(i) { 100 * (1.002**(i < turn ? i : (2 * turn) - i)) }
    { "UP" => rising, "DOWN" => ->(i) { 10_000 / rising.call(i) }, "BND" => ->(_i) { 50 } }.each do |symbol, close|
      seed_asset_values(create(:etf, symbol: symbol), days) { |_day, i| { close: close.call(i).round(4), volume: 1_000 + i } }
    end
  end

  def test_of(symbols: %w[UP DOWN], ends_on: to)
    config = Arena::StrategyRegistry.config_for("rotation", { "symbols" => symbols, "top_n" => 1, "months" => 1, "refuge" => "BND" })
    backtest = create(:arena_backtest, strategy_key: "rotation", horizon: "continuous", config: config, starts_on: from, ends_on: ends_on)
    Arena::BacktestRecordingService.call(backtest: backtest, run: Arena::ReplayService.call(agent: backtest.agent, starts_on: from, ends_on: ends_on))
    backtest.reload
  end

  it "follows the one that rises, beside an equal split of the two and later starts", :aggregate_failures do
    backtest = test_of

    expect(backtest.final_value).to be > 140_000
    expect(backtest.rounds.sole.trades_count).to eq(3)
    expect(backtest.even_split_size).to eq(2)
    expect(backtest.even_split.last.last).to be_between(95_000, 110_000)
    expect(backtest.late_starts.size).to eq(4)
    expect(backtest).to have_attributes(trade_record: nil, random_dates: nil, untouched: [])
  end

  it "keeps the day from which it could compare an asset that is younger than the test" do
    days = (Date.new(2025, 5, 1)..to).select(&:on_weekday?)
    seed_asset_values(create(:etf, symbol: "NEW"), days) { |_day, i| { close: 50, volume: 1_000 + i } }

    expect(test_of(symbols: %w[UP DOWN NEW]).late_assets).to eq([%w[NEW 2025-06-02]])
  end

  it "begins again later only in a test of 250 days or more" do
    days = (from..to).select(&:on_weekday?)

    expect([days[249], days[248]].map { |last| test_of(ends_on: last).late_starts.size }).to eq([4, 0])
  end

  it "measures a single asset against holding it, without a split that would be the same", :aggregate_failures do
    backtest = test_of(symbols: %w[UP])
    page = Arena::BacktestPage.build(token: backtest.token, ability: Ability.new(nil))

    expect(backtest.benchmark_symbol).to eq("UP")
    expect(page).not_to be_even_split
    expect(backtest.final_value).to be > page.benchmark_final_value
  end
end
