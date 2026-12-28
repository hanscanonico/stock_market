# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A fixed mix through MCP" do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:sixty_forty) { { strategy: "fixed_mix", settings: { mix: [{ symbol: "vti", percent: 60 }, { symbol: "BND", percent: 30 }], rebalance: "month" } } }

  before do
    days = (Date.new(2024, 12, 2)..Date.new(2025, 3, 28)).select(&:on_weekday?)
    { "VTI" => 1, "BND" => 0 }.each do |symbol, step|
      seed_asset_values(create(:etf, symbol: symbol), days) { |_day, i| { close: 100 + (i * step), volume: 1_000 + i } }
    end
    create(:foreign_exchange, symbol: "EURUSD=X", asset_values_count: 2)
  end

  it "is tested, compared with itself left alone, and given back as it was asked", :aggregate_failures do
    asked = ask("run_backtest", **sixty_forty, from: "2025-01-02")
    expect(asked).to include("backtest" => "started", "strategy" => "Fixed mix",
                             "does" => ["Holds 60% VTI and 30% BND", "Keeps the other 10% in cash", "Rebalances on the first trading day of each month"],
                             "settings" => { "mix" => [{ "symbol" => "VTI", "percent" => 60.0 }, { "symbol" => "BND", "percent" => 30.0 }], "rebalance" => "month" })
    perform_enqueued_jobs(only: Arena::BacktestJob)

    done = ask("get_backtest", id: asked["id"])
    expect(done["result"]).to include("return_percent" => a_value > 0, "buys_and_sells" => a_value > 4)
    expect(done["result"].keys & %w[trades_closed trades_won]).to be_empty
    expect(done["compared_with_never_rebalancing"]).to include("return_percent" => a_value > done["result"]["return_percent"], "largest_fall_percent" => a_kind_of(Float))
    expect(done["verdict"]).to include(a_string_starting_with("Never rebalanced, the same mix would have become"))
    expect(done).not_to have_key("compared_with_equal_split")
    expect(ask("run_backtest", strategy: "fixed_mix", settings: done["settings"], from: "2025-01-02")).to include("backtest" => "already asked for")
  end

  it "runs live, in any order, every year unless told otherwise" do
    settings = { mix: sixty_forty[:settings][:mix].reverse }

    expect(ask("create_arena_agent", name: "Lazy", strategy: "fixed_mix", settings: settings)["settings"])
      .to eq("mix" => [{ "symbol" => "VTI", "percent" => 60.0 }, { "symbol" => "BND", "percent" => 30.0 }], "rebalance" => "year")
  end

  it "says what is wrong with it, and creates nothing", :aggregate_failures do
    refused = ->(*parts) { refusal_of("run_backtest", strategy: "fixed_mix", settings: { mix: parts }) }

    expect(refused.call({ symbol: "VTI", percent: 80 }, { symbol: "BND", percent: 30 })).to eq("No backtest was started: The percentages add up to 110%. They can't go over 100%.")
    expect(refused.call({ symbol: "VTI", percent: 0.4 })).to end_with("Give VTI a percentage between 1 and 100.")
    expect(refused.call({ symbol: "EURUSD=X", percent: 50 })).to end_with("A strategy can't trade EURUSD=X.")
    expect(refusal_of("create_arena_agent", name: "Empty", strategy: "fixed_mix")).to end_with("Choose at least one asset and its percentage.")
    expect(refusal_of("run_backtest", strategy: "fixed_mix", settings: { mix: [{ symbol: "VTI", percent: 60 }], rebalance: "week" }))
      .to end_with("Rebalance must be year, quarter, month or never")
    expect(ask("run_backtest", strategy: "fixed_mix", settings: { mix: [{ symbol: "NOPE", percent: 50 }] })).to include('no asset with the symbol "NOPE"')
    expect(Arena::Backtest.count + Arena::Agent.count).to eq(0)
  end

  it "keeps the settings of rules and those of a mix apart", :aggregate_failures do
    expect(refusal_of("run_backtest", strategy: "fixed_mix", settings: { **sixty_forty[:settings], top_n: 2, symbols: ["VTI"] }))
      .to eq("fixed_mix doesn't use top_n and symbols. It takes: mix, rebalance.")
    expect(refusal_of("run_backtest", strategy: "custom_rules", settings: { rebalance: "month" })).to start_with("custom_rules doesn't use rebalance. It takes: top_n, buy, sell")
  end

  it "is described in French", :aggregate_failures do
    user.update!(locale: "fr")
    created = ask("create_arena_agent", name: "Tranquille", **sixty_forty)

    expect(created["strategy"]).to eq("Répartition fixe")
    expect(created["does"].first.tr("\u00a0", " ")).to eq("Détient VTI (60 %) et BND (30 %)")
  end
end
