# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Versions do
  let(:user) { create(:user) }

  before { %w[SPY QQQ].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) } }

  # Buys under an RSI of +below+: each threshold is another version of the strategy.
  def tested(below: 30, symbols: ["SPY"], owner: user, **attributes)
    rule = { "indicator_kind" => "rsi", "period" => 14, "output" => "value" }
    rules = { "symbols" => symbols, "buy" => [rule.merge("comparator" => "is_below", "threshold" => below)],
              "sell" => [rule.merge("comparator" => "is_above", "threshold" => 90)] }
    create(:arena_backtest, :own_rules, user: owner, starts_on: Date.new(2015, 1, 2), ends_on: Date.new(2024, 12, 31),
                                        config: Arena::StrategyRegistry.config_for("custom_rules", rules), **attributes)
  end

  def versions_of(backtest) = described_class.of(backtest)

  it "notes the assets traded, in order" do
    expect(tested(symbols: %w[SPY QQQ]).traded_symbols).to eq("QQQ SPY")
  end

  it "says nothing of a first version" do
    expect(versions_of(tested)).to be_nil
  end

  it "counts the second, tenth and fiftieth version on one asset", :aggregate_failures do
    tests = (1..50).map { |n| tested(below: n) }

    expect([2, 10, 50].map { |n| versions_of(tests[n - 1]).count }).to all(eq(50))
    expect(versions_of(tests.first).symbols).to eq(["SPY"])
  end

  it "counts the versions tried after a test as well as before it" do
    first = tested(below: 20)
    tested(below: 25)
    tested(below: 30)

    expect(versions_of(first).count).to eq(3)
  end

  it "leaves out the same rules on newer dates or without costs" do
    original = tested
    tested(ends_on: Date.new(2026, 6, 30))
    tested(config: original.config.merge("frictionless" => true))

    expect(versions_of(original)).to be_nil
  end

  it "counts the same list written in another order once" do
    tested(symbols: %w[SPY QQQ])

    expect(versions_of(tested(symbols: %w[QQQ SPY]))).to be_nil
  end

  it "counts the same conditions in another order once" do
    rule = { "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_below" }
    first = tested
    tested(config: first.config.merge("buy" => [rule.merge("threshold" => 40), rule.merge("threshold" => 35)]))
    swapped = tested(config: first.config.merge("buy" => [rule.merge("threshold" => 35), rule.merge("threshold" => 40)]))

    expect(versions_of(swapped).count).to eq(2)
  end

  it "keys the rules as the database gives them back" do
    stored = Arena::Backtest.find(tested.id)

    expect(described_class.rules_key(strategy_key: stored.strategy_key, horizon: stored.horizon, config: stored.config))
      .to eq(stored.rules_key)
  end

  it "reads the versions of several tests in one query", :aggregate_failures do
    tests = [tested(below: 20), tested(below: 25), tested(below: 30, symbols: %w[QQQ])]

    expect(count_queries { described_class.of_all(tests) }).to eq(1)
    expect(described_class.of_all(tests).transform_values(&:count)).to eq(tests.first.id => 2, tests.second.id => 2)
  end

  it "counts tests still running, but not those that failed or stalled" do
    tested(below: 20, status: "failed")
    tested(below: 25, status: "running", started_at: 4.hours.ago)
    tested(below: 35, status: "queued")

    expect(versions_of(tested).count).to eq(2)
  end

  it "leaves out other members, other assets and years that don't overlap", :aggregate_failures do
    tested(below: 20, owner: create(:user))
    tested(below: 25, symbols: %w[QQQ])
    tested(below: 35, symbols: %w[SPY QQQ])
    tested(below: 40, starts_on: Date.new(2005, 1, 3), ends_on: Date.new(2015, 1, 1))
    tested(below: 45, starts_on: Date.new(2005, 1, 3), ends_on: Date.new(2015, 1, 2))

    expect(versions_of(tested).count).to eq(2)
  end

  it "says nothing of tests of nobody's, or of strategies free to trade a whole category", :aggregate_failures do
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")
    expect(versions_of(create(:arena_backtest, :example, example_symbol: "SPY"))).to be_nil

    create(:arena_backtest, :succeeded, user: user, config: { "top_n" => 3, "lookback" => 5, "frictionless" => false })
    expect(versions_of(create(:arena_backtest, :succeeded, user: user))).to be_nil
  end

  describe "#luck_pct" do
    def chance(beaten, count)
      versions = described_class.new(count: count, symbols: ["SPY"],
                                     random_dates: Arena::RandomDates.new(random_beaten_pct: beaten, random_low_value: 1,
                                                                          random_median_value: 2, random_high_value: 3))
      versions.luck_pct
    end

    it "gives the chance that luck alone puts the best of that many as high", :aggregate_failures do
      expect([2, 10, 50].map { |count| chance(95, count).round(1) }).to eq([9.9, 40.7, 92.7])
      expect(chance(50, 3).round(1)).to eq(87.5)
    end

    it "counts the draws at least as good, and one more for the test itself" do
      expect(chance(99, 2)).to be_within(1e-9).of((1 - ((1 - (11.0 / 1001))**2)) * 100)
    end

    it "counts beating every random date as one chance in 1,001, not none" do
      expect(chance(100, 12)).to be_within(1e-9).of((1 - ((1000.0 / 1001)**12)) * 100)
    end

    it "never gives less than the share as printed, rounded down" do
      expect(chance(99.9, 2)).to be_within(1e-9).of((1 - (0.99**2)) * 100)
    end

    it "gives none for a result that random dates usually matched" do
      expect(chance(49.9, 12)).to be_nil
    end

    it "gives none without random dates" do
      expect(described_class.new(count: 12, random_dates: nil, symbols: ["SPY"]).luck_pct).to be_nil
    end
  end
end
