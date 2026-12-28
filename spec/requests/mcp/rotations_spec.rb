# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A rotation through MCP" do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:settings) { { symbols: %w[xlk XLE XLU], top_n: 1, months: 2, refuge: "bnd", rebalance: "month" } }

  # XLK rises, XLE falls, XLU rises less, and BND doesn't move.
  before do
    days = (Date.new(2024, 9, 2)..Date.new(2025, 3, 28)).select(&:on_weekday?)
    { "XLK" => 1, "XLE" => -0.3, "XLU" => 0.2, "BND" => 0 }.each do |symbol, step|
      seed_asset_values(create(:etf, symbol: symbol), days) { |_day, i| { close: 100 + (i * step), volume: 1_000 + i } }
    end
  end

  it "is tested, compared with its list, and given back as it was asked", :aggregate_failures do
    asked = ask("run_backtest", strategy: "rotation", settings: settings, from: "2025-01-02")
    expect(asked).to include("backtest" => "started", "strategy" => "Rotation",
                             "does" => ["Holds the asset that rose the most over the last 2 months, among XLE, XLK, and XLU",
                                        "Holds BND instead if it fell", "Chooses again every month, counted from the day it starts"],
                             "settings" => { "symbols" => %w[XLE XLK XLU], "top_n" => 1, "months" => 2, "rebalance" => "month", "refuge" => "BND" })
    perform_enqueued_jobs(only: Arena::BacktestJob)

    done = ask("get_backtest", id: asked["id"])
    expect(done["result"]).to include("return_percent" => a_value > 0)
    expect(done["result"].keys & %w[trades_closed trades_won]).to be_empty
    expect(done["compared_with_equal_split"]).to include("assets" => 3, "return_percent" => a_value < done["result"]["return_percent"])
    expect(ask("run_backtest", strategy: "rotation", settings: done["settings"], from: "2025-01-02")).to include("backtest" => "already asked for")
  end

  it "runs live, with six months and a monthly choice unless told otherwise" do
    created = ask("create_arena_agent", name: "Sectors", strategy: "rotation", settings: { symbols: %w[XLK XLE], refuge: "Cash" })

    expect(created["settings"]).to eq("symbols" => %w[XLE XLK], "top_n" => 2, "months" => 6, "rebalance" => "month", "refuge" => "cash")
  end

  it "starts over with each round of a fixed length" do
    asked = ask("run_backtest", strategy: "rotation", settings: settings, from: "2025-01-02", rounds: "month")

    expect(asked["does"].last).to eq("Starts over with each round")
  end

  it "tells its own numbers from those of the other strategies", :aggregate_failures do
    run_backtest = mcp_request("tools/list", token: token)["result"]["tools"].find { |tool| tool["name"] == "run_backtest" }
    numbers = run_backtest.dig("inputSchema", "properties", "settings", "properties")

    expect(numbers["top_n"]).to include("minimum" => 1, "maximum" => 10, "description" => a_string_including("5 unless given (3 for rotation, 10 for market_baseline)"))
    expect(numbers["months"]).to include("minimum" => 1, "maximum" => 12, "description" => a_string_ending_with("6 unless given"))
  end

  it "says what is wrong with it, and creates nothing", :aggregate_failures do
    refused = ->(**changes) { refusal_of("run_backtest", strategy: "rotation", settings: { **settings, **changes }.compact) }

    expect(refused.call(symbols: nil)).to eq("No backtest was started: Give it assets to choose from.")
    expect(refused.call(top_n: 3, refuge: nil)).to include("It would always hold everything on its list.")
    expect(refused.call(top_n: 4)).to eq(I18n.t("assistant.more_places_than_symbols", places: 4, count: 3))
    expect(refused.call(rebalance: "never")).to eq("No backtest was started: Rebalance must be week, month, quarter or year")
    expect(ask("run_backtest", strategy: "rotation", settings: { **settings, refuge: "NOPE" })).to include('no asset with the symbol "NOPE"')
    expect(refusal_of("run_backtest", strategy: "rotation", settings: { **settings, mix: [], buy: [] }))
      .to eq("rotation doesn't use mix and buy. It takes: top_n, months, symbols, rebalance, refuge.")
    expect(Arena::Backtest.count + Arena::Agent.count).to eq(0)
  end

  it "is described in French" do
    user.update!(locale: "fr")
    created = ask("create_arena_agent", name: "Secteurs", strategy: "rotation", settings: { symbols: %w[XLK XLE XLU], top_n: 2, refuge: "cash" })

    expect(created["does"]).to eq(["Détient à parts égales les 2 actifs qui ont le plus monté au cours des 6 derniers mois, parmi XLE, XLK et XLU",
                                   "Détient des liquidités à la place de ceux qui ont baissé", "Choisit de nouveau chaque mois, à compter du premier jour"])
  end
end
