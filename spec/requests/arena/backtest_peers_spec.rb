# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena test next to the well-known strategies" do
  def rows = response.parsed_body.css("#peers tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }

  def series(values) = values.map { |day, value| [day, value.to_f] }

  def known(key, values)
    create(:arena_backtest, :example, example_key: key, example_symbol: "SPY", equity: series(values),
                                      benchmark: series("2024-01-02" => 100_000, "2024-07-01" => 80_000, "2025-12-31" => 130_000))
  end

  def own(values, symbols: ["SPY"], frictionless: false)
    rules = Arena::RuleTemplate.find("golden_cross").config.merge("symbols" => symbols)
    config = Arena::StrategyRegistry.config_for("custom_rules", rules, frictionless: frictionless)
    create(:arena_backtest, :own_rules, equity: series(values), config: config)
  end

  def sentence = response.parsed_body.at_css("#peers").ancestors("section").first.at_css("p").text.squish

  def store_known
    known("golden_cross", "2024-01-02" => 99_950, "2024-07-01" => 90_000, "2025-12-31" => 150_000)
    known("breakout", "2024-01-02" => 100_000, "2024-07-01" => 110_000, "2025-12-31" => 120_000)
    known("rsi_2", "2024-01-02" => 100_000, "2024-07-01" => 95_000, "2025-12-31" => 105_000)
  end

  before { %w[SPY QQQ KO].each { |symbol| create(:stock, symbol: symbol, asset_values_count: 2) } }

  context "with three of them on the same asset" do
    before { store_known }

    it "sets a user's rules among them and holding, over the days they share", :aggregate_failures do
      get arena_backtest_path(own({ "2024-01-02" => 100_000, "2024-07-01" => 70_000, "2025-12-31" => 110_000, "2026-01-02" => 500_000 }))

      expect(rows).to eq([["Golden cross", "$150,000", "-9.95%"], ["Simply holding", "$130,000", "-20.00%"],
                          ["Breakout", "$120,000", "0.00%"], ["These rules", "$110,000", "-30.00%"], ["2-day RSI", "$105,000", "-5.00%"]])
      expect(sentence).to eq("2 of the 3 well-known strategies made more than these rules on the S&P 500 (SPY).")
      expect(response.parsed_body.text.squish).to include("from January 2, 2024 to December 31, 2025, trading costs included. Compare")
    end

    it "measures them from the first day of a test that begins later", :aggregate_failures do
      get arena_backtest_path(own({ "2024-07-01" => 99_950, "2025-12-31" => 200_000 }))

      expect(rows.map { |cells| cells.first(2) })
        .to eq([["These rules", "$200,000"], ["Golden cross", "$166,667"], ["Simply holding", "$162,500"],
                ["2-day RSI", "$110,526"], ["Breakout", "$109,091"]])
      expect(sentence).to start_with("None of the 3 well-known strategies made more than these rules")
      expect(response.body).to include("Some tests began earlier")
    end

    it "claims nothing over a strategy that did as well, and says so if all did better", :aggregate_failures do
      get arena_backtest_path(own({ "2023-12-01" => 100_000, "2024-01-02" => 100_000, "2025-12-31" => 150_000 }))
      expect(rows.map(&:first).first(2)).to eq(["Golden cross", "These rules"])
      expect(sentence).to start_with("None of the 3")
      expect(response.body).to include("Some tests began earlier")

      get arena_backtest_path(own({ "2024-01-02" => 100_000, "2025-12-31" => 50_000 }))
      expect(sentence).to start_with("All 3 well-known strategies made more than these rules")
    end

    it "speaks French", :aggregate_failures do
      { 200_000 => "Aucune des 3 stratégies connues n'a rapporté plus que ces règles sur",
        130_000 => "Une seule des 3 stratégies connues a rapporté plus que ces règles sur",
        110_000 => "2 des 3 stratégies connues ont rapporté plus que ces règles sur",
        50_000 => "Les 3 stratégies connues ont toutes rapporté plus que ces règles sur" }.each do |final, answer|
        get arena_backtest_path(own({ "2024-01-02" => 100_000, "2025-12-31" => final })), headers: { "Accept-Language" => "fr" }

        expect(sentence).to start_with(answer)
      end
    end

    it "takes holding from a test that followed the price, and does without it if none did", :aggregate_failures do
      backtest = own({ "2024-01-02" => 100_000, "2025-12-31" => 110_000 })
      stored = Arena::Backtest.asset_examples.order(:id)
      stored.first.update!(benchmark: [])
      get arena_backtest_path(backtest)
      expect(rows).to include(["Simply holding", "$130,000", "-20.00%"])

      stored.each { |test| test.update!(benchmark: series("2024-01-02" => 100_000)) }
      get arena_backtest_path(backtest)
      expect(rows.map(&:first)).to eq(["Golden cross", "Breakout", "These rules", "2-day RSI"])
    end

    it "leaves the comparison out where it wouldn't be fair", :aggregate_failures do
      long = { "2024-01-02" => 100_000, "2025-12-31" => 130_000 }
      { "several assets" => own(long, symbols: %w[SPY QQQ]), "an asset without such tests" => own(long, symbols: ["KO"]),
        "a whole category" => own(long, symbols: []), "no trading costs" => own(long, frictionless: true),
        "a short test" => own({ "2025-03-03" => 100_000, "2025-12-31" => 130_000 }),
        "years they don't cover" => own({ "2020-01-02" => 100_000, "2025-12-31" => 130_000 }),
        "one of their own pages" => Arena::Backtest.asset_examples.first }.each do |reason, backtest|
        get arena_backtest_path(backtest)

        expect(response).to have_http_status(:ok), reason
        expect(response.body).not_to include('id="peers"'), reason
      end
    end
  end

  it "waits for three well-known strategies" do
    known("200_day_average", {})
    known("golden_cross", "2024-01-02" => 100_000, "2025-12-31" => 150_000)
    known("breakout", "2024-01-02" => 100_000, "2025-12-31" => 120_000)
    known("rsi_2", "2024-01-02" => 100_000, "2024-03-01" => 120_000)
    get arena_backtest_path(own({ "2024-01-02" => 100_000, "2025-12-31" => 110_000 }))

    expect(response.body).not_to include('id="peers"')
  end
end
