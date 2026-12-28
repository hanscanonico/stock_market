# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An agent that rotates" do
  let(:first_day) { Date.new(2026, 1, 15) }
  let(:next_month) { Date.new(2026, 2, 16) } # February 15 is a Sunday
  let(:agent) do
    config = Arena::StrategyRegistry.config_for("rotation", { "symbols" => %w[AAA BBB CCC], "top_n" => 2, "months" => 1, "refuge" => "BND" })
    create(:arena_agent, strategy_key: "rotation", horizon: "continuous", public: false, user: create(:user), config: config)
  end

  # Until mid-January A and B rise and C falls. Then A falls, B rises on and C rises the most.
  before do
    { "AAA" => [100, 110, 105], "BBB" => [100, 120, 140], "CCC" => [100, 90, 180], "BND" => [50, 50, 50] }.each do |symbol, closes|
      days = (Date.new(2025, 12, 1)..Date.new(2026, 2, 27)).select(&:on_weekday?)
      seed_asset_values(create(:etf, symbol: symbol), days) { |day, i| { close: closes[phase(day)], volume: 1_000 + i } }
    end
  end

  def phase(day)
    return 0 if day < Date.new(2026, 1, 12)

    day < Date.new(2026, 2, 9) ? 1 : 2
  end

  def run(*days) = run_days(agent, *days)
  def round = agent.current_round

  def shares(on:) = shares_of_the_whole(round, on: on)

  it "holds the two that rose the most in equal parts, and leaves them alone for a month", :aggregate_failures do
    run(first_day)
    expect(shares(on: first_day)).to eq("AAA" => 50.0, "BBB" => 50.0)

    expect { run(first_day + 1, next_month - 3) }.not_to change(Arena::Trade, :count)
  end

  it "then sells the one that fell out, and brings the two it holds back to equal parts", :aggregate_failures do
    run(first_day, next_month)

    expect(shares(on: next_month)).to eq("BBB" => 50.0, "CCC" => 50.0)
    expect(round.trades.where(executed_on: next_month).order(:id).map { |trade| [trade.asset.symbol, trade.side] })
      .to eq([%w[BBB sell], %w[AAA sell], %w[CCC buy]])
    expect { run(next_month, next_month + 1) }.not_to change(Arena::Trade, :count)
  end

  it "makes its first choice as soon as it has something to compare", :aggregate_failures do
    agent.update_columns(config: agent.config.merge("months" => 2))
    two_months_in = Date.new(2026, 2, 2)

    expect { run(first_day) }.not_to change(Arena::Trade, :count)
    run(two_months_in)
    expect(shares(on: two_months_in)).to eq("AAA" => 50.0, "BBB" => 50.0)
  end

  context "with all of them falling until the day of the next choice, and cash to fall back on" do
    let(:sunday) { next_month - 1 }

    def closes_of(*symbols) = Assets::Value.where(asset: Asset.where(symbol: symbols))

    before do
      agent.update_columns(config: agent.config.merge("refuge" => "cash"))
      closes_of("AAA", "BBB", "CCC").update_all("close = 100 - (date - DATE '2025-12-01') / 2.0")
      closes_of("CCC").where(date: next_month..).update_all(close: 200)
      seed_asset_values(create(:crypto, symbol: "OPEN-USD"), [sunday, next_month]) { |_day, i| { close: 10, volume: 1_000 + i } }
    end

    it "stays in cash until then, even if one rises in the meantime" do
      closes_of("AAA").where(date: first_day + 5).update_all(close: 300)

      expect { run(first_day, first_day + 5) }.not_to change(Arena::Trade, :count)
    end

    it "chooses on the first day that its list trades, whatever other markets do", :aggregate_failures do
      expect { run(first_day, sunday) }.not_to change(Arena::Trade, :count)

      run(next_month)
      expect(shares(on: next_month)).to eq("CCC" => 50.0)
    end
  end

  context "with only one that rose" do
    before { Asset.find_by_symbol("BBB").asset_values.where(date: Date.new(2026, 1, 12)..).update_all(close: 80) }

    it "gives the other place to what it falls back on" do
      run(first_day)

      expect(shares(on: first_day)).to eq("AAA" => 50.0, "BND" => 50.0)
    end

    it "keeps that place in cash without anything to fall back on", :aggregate_failures do
      agent.update_columns(config: agent.config.merge("refuge" => "cash"))
      run(first_day)

      expect(shares(on: first_day)).to eq("AAA" => 50.0)
      expect(round.cash_balance).to eq(50_000)
    end
  end
end
