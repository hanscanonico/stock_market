# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A rotation on the Arena's pages" do
  let(:user) { create(:user, :pro) }
  let(:config) do
    Arena::StrategyRegistry.config_for("rotation", { "symbols" => %w[XLE XLK XLU], "top_n" => 2, "months" => 6, "refuge" => "BND", "rebalance" => "quarter" })
  end
  let(:backtest) do
    create(:arena_backtest, :succeeded, user: user, strategy_key: "rotation", config: config, horizon: "continuous", even_split_size: 3,
                                        starts_on: Date.new(2024, 1, 2), ends_on: Date.new(2025, 12, 31), final_value: 118_000, total_return_pct: 18,
                                        equity: [["2024-01-02", 100_000.0], ["2025-12-31", 118_000.0]],
                                        benchmark: [["2024-01-02", 100_000.0], ["2025-12-31", 130_000.0]], benchmark_symbol: "SPY",
                                        even_split: [["2024-01-02", 100_000.0], ["2025-12-31", 125_000.0]])
  end

  before do
    %w[XLE XLK XLU BND].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2, current_price_date: Date.new(2025, 12, 31)) }
    sign_in user
  end

  def chosen(field) = response.parsed_body.css("[name='config[#{field}]']").reject { |input| input.ancestors("fieldset[disabled]").any? }
  def options(field) = chosen(field).flat_map { |select| select.css("option[selected]").pluck("value") }

  it "says what it does once, in sentences, beside an equal split of its list", :aggregate_failures do
    get arena_backtest_path(backtest)

    expect(main_text).to include("Holds in equal parts the 2 assets that rose the most over the last 6 months, among XLE, XLK, and XLU",
                                 "Holds BND in place of any that fell", "Chooses again every three months, counted from the day it starts",
                                 "An equal split across every asset on its list, renewed each year, gave $125,000.")
    expect(main_text).not_to include("Maximum holdings")
    expect(main_text).not_to include("Months to look back")
    expect(main_text).not_to include("Starts over with each round")
  end

  it "says that it starts over with each round, for a test as for an agent", :aggregate_failures do
    backtest.update_columns(horizon: "month")
    agent = create(:arena_agent, user: user, strategy_key: "rotation", config: config, horizon: "month")

    [arena_backtest_path(backtest), alpha_arena_agent_path(agent.slug)].each do |page|
      get page
      expect(main_text).to include("Chooses again every three months, counted from the day it starts Starts over with each round")
    end
  end

  it "tells a rotation from another in the list of tests" do
    backtest
    get arena_backtests_path

    expect(main_text).to include("Rotation Holds in equal parts the 2 assets that rose the most over the last 6 months, among XLE, XLK, and XLU")
  end

  it "opens the form on the same rotation, without an asset that is gone", :aggregate_failures do
    backtest
    Asset.find_by_symbol("XLU").update_columns(asset_values_count: 0)
    get new_arena_backtest_path(from: backtest.token)

    expect(options("symbols][")).to match_array(%w[XLE XLK])
    expect([*options("rebalance"), *options("refuge")]).to eq(%w[quarter BND])
    expect(%w[top_n months].map { |field| chosen(field).first["value"] }).to eq(%w[2 6])
    expect(main_text).to include("No longer traded, so left out: XLU.")
  end

  it "carries a rotation from its test into the form of a live agent", :aggregate_failures do
    get arena_backtest_path(backtest)
    get response.parsed_body.at_css("a[href^='#{new_arena_agent_path}?']")["href"]

    expect(options("symbols][")).to match_array(%w[XLE XLK XLU])
    expect(options("refuge")).to eq(%w[BND])
  end

  it "says which settings changed between two tests" do
    longer = create(:arena_backtest, :succeeded, user: user, strategy_key: "rotation", config: config.merge("months" => 12), horizon: "continuous",
                                                 starts_on: backtest.starts_on, ends_on: backtest.ends_on, origin_id: backtest.id, equity: backtest.equity)
    get arena_backtest_path(longer)

    changed = response.parsed_body.css("#comparison tbody tr:first-child td").map { |cell| cell.text.squish }
    expect(changed).to eq([6, 12].map { |months| "Holds in equal parts the 2 assets that rose the most over the last #{months} months, among XLE, XLK, and XLU" })
  end
end
