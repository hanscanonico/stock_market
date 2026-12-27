# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A fixed mix on the Arena's pages" do
  let(:user) { create(:user, :pro) }
  let(:config) do
    Arena::StrategyRegistry.config_for("fixed_mix", { "mix" => [{ "symbol" => "SPY", "percent" => 60 }, { "symbol" => "IEF", "percent" => 40 }], "rebalance" => "quarter" })
  end
  let(:years) { { starts_on: Date.new(2024, 1, 2), ends_on: Date.new(2025, 12, 31), horizon: "continuous" } }
  let(:backtest) do
    create(:arena_backtest, :succeeded, user: user, strategy_key: "fixed_mix", config: config, **years, final_value: 118_000, total_return_pct: 18,
                                        equity: [["2024-01-02", 100_000.0], ["2025-04-08", 90_000.0], ["2025-12-31", 118_000.0]],
                                        untouched: [["2024-01-02", 100_000.0], ["2025-04-08", 84_000.0], ["2025-12-31", 121_500.0]])
  end

  before do
    %w[SPY IEF].each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2, current_price_date: Date.new(2025, 12, 31)) }
    sign_in user
  end

  # The config a browser would send: disabled fieldsets are left out, selects send their chosen option or the first.
  def submitted_config
    fields = response.parsed_body.css("[name^=config]").reject { |field| field.ancestors("fieldset[disabled]").any? }
    pairs = fields.map { |field| [field["name"], field["value"] || field.at_css("option[selected]")&.[]("value")] }
    Rack::Utils.parse_nested_query(pairs.map { |pair| pair.map { |text| CGI.escape(text.to_s) }.join("=") }.join("&"))["config"]
  end

  it "shows a test beside the same mix never rebalanced, on the chart too", :aggregate_failures do
    get arena_backtest_path(backtest)

    expect(main_text).to include("Holds 60% SPY and 40% IEF", "Rebalances on the first trading day of each quarter", "Same mix, never rebalanced $121,500")
    expect(main_text).to include("Never rebalanced, the same mix would have become $121,500: $3,500 more. Its worst drop from a high would have been -16.00%, instead of -10.00%.")
    lines = JSON.parse(response.parsed_body.at_css("[data-stock-chart-data-value]")["data-stock-chart-data-value"])["datasets"]
    expect(lines.pluck("name")).to eq(["Fixed mix", "Not rebalanced"])
    expect(lines.last["data"]).to eq([100_000.0, 84_000.0, 121_500.0])
  end

  it "says so for a mix that rebalancing helped, in French too", :aggregate_failures do
    backtest.update!(untouched: [["2024-01-02", 100_000.0], ["2025-12-31", 115_000.0]])
    get arena_backtest_path(backtest)
    expect(main_text).to include("would have become $115,000: $3,000 less.")

    user.update!(locale: "fr")
    get arena_backtest_path(backtest)
    expect(main_text.gsub(/[[:space:]]/, " ")).to include("serait devenue 115 000 $ : 3 000 $ de moins.")
  end

  it "tells a mix from another in the list of tests" do
    backtest
    get arena_backtests_path

    expect(main_text).to include("Fixed mix Holds 60% SPY and 40% IEF")
  end

  it "opens the form on the same mix, without an asset that is gone", :aggregate_failures do
    backtest
    Asset.find_by_symbol("IEF").update_columns(asset_values_count: 0)
    get new_arena_backtest_path(from: backtest.token)

    expect(submitted_config["mix"].values.first(3)).to eq([{ "symbol" => "SPY", "percent" => "60" }, { "symbol" => "", "percent" => "40" }, { "symbol" => "", "percent" => "" }])
    expect(submitted_config["rebalance"]).to eq("quarter")
    expect(main_text).to include("No longer traded, so left out: IEF.")
  end

  it "carries a mix from its test into the form of a live agent" do
    get arena_backtest_path(backtest)
    get response.parsed_body.at_css("a[href^='#{new_arena_agent_path}?']")["href"]

    expect(submitted_config).to include("rebalance" => "quarter", "mix" => a_hash_including("0" => { "symbol" => "SPY", "percent" => "60" }))
  end

  it "adds up what the purchases of a holding cost, on the page of an agent" do
    agent = create(:arena_agent, :private_agent, user: user, strategy_key: "fixed_mix", config: config)
    asset = Asset.find_by_symbol("SPY")
    seed_asset_values(asset, [Date.new(2025, 12, 1), Date.new(2025, 12, 2)]) { { close: 100, volume: 10 } }
    round = create(:arena_round, agent: agent, horizon: "continuous", started_on: Date.new(2025, 12, 1), ends_on: nil, cash_balance: 1_000)
    create(:arena_position, round: round, asset: asset, shares: 100, entry_price: 100, entry_date: Date.new(2025, 12, 1))
    create(:arena_snapshot, round: round, date: Date.new(2025, 12, 2), total_value: 11_000)
    { Date.new(2025, 11, 3) => 9, Date.new(2025, 12, 1) => 2.5, Date.new(2025, 12, 2) => 1.25 }.each do |day, fee|
      create(:arena_trade, round: round, asset: asset, side: "buy", shares: 1, price: 100, fee: fee, executed_on: day)
    end
    get alpha_arena_agent_path(agent.slug)

    expect(response.parsed_body.at_css(".assets-table tbody tr").text.squish).to include("$3.75")
  end
end
