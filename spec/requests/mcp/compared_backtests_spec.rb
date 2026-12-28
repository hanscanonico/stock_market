# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Comparing backtests through MCP" do
  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:older) do
    create(:arena_backtest, :own_rules, user: user, name: "RSI under 30", benchmark_symbol: "SPY",
                                        equity: [["2024-01-01", 100_000.0], ["2024-07-01", 200_000.0], ["2025-07-31", 300_000.0]],
                                        benchmark: [["2024-01-01", 100_000.0], ["2024-07-01", 110_000.0], ["2025-07-31", 132_000.0]])
  end
  let(:newer) { create(:arena_backtest, :succeeded, user: user, equity: [["2024-07-01", 100_000.0], ["2024-12-31", 90_000.0], ["2025-12-31", 110_000.0]]) }

  def compare(*tests) = ask("compare_backtests", ids: tests.map(&:token))
  def refusal(*tests) = refusal_of("compare_backtests", ids: tests.map(&:token))

  it "counts each over the days they share, the best first, next to the benchmark held", :aggregate_failures do
    answer = compare(newer, older)

    expect(answer).to include("from" => "2024-07-01", "to" => "2025-07-31", "each_starts_with_usd" => 100_000.0)
    expect(answer["backtests"].map { |test| test.slice("id", "name", "strategy", "ended_with_usd", "return_percent", "return_percent_a_year", "largest_fall_percent") })
      .to eq([{ "id" => older.token, "name" => "RSI under 30", "strategy" => "Custom rules", "ended_with_usd" => 150_000.0, "return_percent" => 50.0, "return_percent_a_year" => 45.49, "largest_fall_percent" => 0.0 },
              { "id" => newer.token, "strategy" => "Momentum Rider", "ended_with_usd" => 90_000.0, "return_percent" => -10.0, "return_percent_a_year" => -9.28, "largest_fall_percent" => -10.0 }])
    expect(answer["holding"]).to eq("symbol" => "SPY", "ended_with_usd" => 120_000.0, "return_percent" => 20.0, "return_percent_a_year" => 18.36, "largest_fall_percent" => 0.0, "trading_costs_counted" => false)
    expect(answer["keep_in_mind"].first).to include("the more you try, the more likely one comes out on top by luck")
    expect(answer["keep_in_mind"].last).to include("money waiting in cash earns nothing")
  end

  it "says why it can't compare some", :aggregate_failures do
    running = create(:arena_backtest, user: user, status: "running")
    later = create(:arena_backtest, :succeeded, user: user, equity: [["2026-01-05", 100_000.0], ["2026-01-30", 90_000.0]])

    expect(refusal(older, running)).to start_with("#{running.token}: This backtest isn't finished.")
    expect(refusal(older, later)).to start_with("These backtests have no days in common")
    expect(compare(older, create(:arena_backtest, :own_rules))).to start_with("The user has no backtest with the id")
  end

  it "says which of them paid no trading costs" do
    free = create(:arena_backtest, :succeeded, user: user, equity: newer.equity, config: newer.config.merge("frictionless" => true))

    expect(compare(newer, free)["backtests"].pluck("id", "trading_costs_counted")).to contain_exactly([newer.token, true], [free.token, false])
  end

  it "is where the list sends for tests over different dates", :aggregate_failures do
    older
    create(:arena_backtest, user: user, starts_on: Date.new(2020, 1, 1))
    expect(ask("list_backtests")).not_to have_key("note")

    newer
    expect(ask("list_backtests")["note"]).to end_with("compare_backtests counts them over the days they share.")
  end

  it "holds nothing next to tests that were compared with nothing" do
    expect(compare(newer, create(:arena_backtest, :succeeded, user: user, equity: newer.equity))).not_to have_key("holding")
  end
end
