# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena signals" do
  include ActiveSupport::Testing::TimeHelpers

  def store(key, symbol, sides = {}, **fields)
    create(:arena_backtest, :example, example_key: key, example_symbol: symbol, sides: sides, **fields)
  end

  def text(css) = response.parsed_body.at_css(css).text.squish

  def rows(label)
    response.parsed_body.css("[aria-label='#{label}'] tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  before { travel_to Time.utc(2025, 5, 1, 12) }

  def columns(label)
    response.parsed_body.css("[aria-label='#{label}'] thead th").map { |cell| cell.text.squish }
  end

  context "with several tests" do
    before do
      store("golden_cross", "SPY", { "2024-12-02" => "buy" })
      store("breakout", "SPY", { "2025-04-23" => "buy", "2025-04-24" => "sell" })
      store("breakout", "QQQ", { "2025-04-01" => "sell", "2025-04-30" => "buy" })
      store("rsi_30_70", "QQQ")
    end

    it "opens with the count, for visitors and for search engines", :aggregate_failures do
      get arena_signals_path

      tally = "With prices up to Apr 30, 2025, 2 of the 4 tests are invested. The others are in cash."
      expect(text(".arena-lead")).to eq(tally)
      expect(response.parsed_body.at_css("meta[name=description]")["content"])
        .to eq("#{tally} Tests that bought in the last 7 days: 1. Tests that sold: 1.")
      expect(response.body).to include("3 well-known strategies on 2 assets", "not advice to buy or sell")
      expect(response.body).not_to include('content="noindex')
    end

    it "lists the last week's trades, newest first, each strategy once" do
      get arena_signals_path

      expect(rows("Latest signals")).to eq([["Apr 30, 2025", "Bought Nasdaq-100 (QQQ)", "Breakout"],
                                            ["Apr 24, 2025", "Sold S&P 500 (SPY)", "Breakout"]])
    end

    it "shows what each strategy holds, with the day it bought or sold" do
      get arena_signals_path

      expect(rows("What each strategy holds"))
        .to eq([["S&P 500 (SPY)", "1 of 2", "Invested since Dec 2, 2024", "In cash since Apr 24", "—"],
                ["Nasdaq-100 (QQQ)", "1 of 2", "—", "Invested since Apr 30", "In cash no trade yet"]])
      expect(columns("What each strategy holds")).to eq(["Asset", "Invested", "Golden cross", "Breakout", "RSI 30 to 70"])
      expect(response.parsed_body.css("[role=region]").pluck("aria-label")).to start_with("What each strategy holds", "Latest signals")
    end

    it "leaves a test that a failed renewal left behind out of every count", :aggregate_failures do
      behind = { data_through: Date.new(2025, 4, 29) }
      store("golden_cross", "QQQ", { "2025-04-01" => "buy" }, **behind)
      store("macd_crossover", "QQQ", { "2025-04-01" => "buy" }, **behind)
      get arena_signals_path

      expect(columns("What each strategy holds")).not_to include("MACD crossover")
      expect(rows("What each strategy holds").last).to start_with("Nasdaq-100 (QQQ)", "1 of 2", "—")
      expect(response.body).to include("2 of the 4 tests are invested", "3 well-known strategies on 2 assets", "4 of the 4 made more")
    end

    it "speaks French", :aggregate_failures do
      get arena_signals_path(locale: :fr)

      expect(text(".arena-lead")).to eq("Avec les prix arrêtés au 30 avril 2025, 2 tests sur 4 sont investis. " \
                                        "Les autres sont en liquidités.")
      expect(rows("Derniers signaux").first).to eq(["30 avr. 2025", "Achat : Nasdaq-100 (QQQ)", "Cassure"])
    end

    it "is linked from the tested strategies, each test and each asset", :aggregate_failures do
      [arena_examples_path, arena_example_path("breakout", "spy"), arena_asset_strategies_path("spy")].each do |path|
        get path
        expect(response.body).to include(%(href="#{arena_signals_path}"))
      end
    end
  end

  it "has no list of trades after a quiet week", :aggregate_failures do
    store("golden_cross", "SPY", { "2025-04-01" => "buy" })
    store("breakout", "SPY", { "2025-04-23" => "sell" })
    get arena_signals_path

    expect(response.body).to include("Tests that bought in the last 7 days: 0. Tests that sold: 0.")
    expect(response.parsed_body.css("table").size).to eq(1)
  end

  it "sends visitors to the tested strategies until there are several tests, without a link back", :aggregate_failures do
    store("golden_cross", "SPY")
    get arena_signals_path
    expect(response).to redirect_to(arena_examples_path)

    get arena_examples_path
    expect(response.body).not_to include(arena_signals_path)
  end
end
