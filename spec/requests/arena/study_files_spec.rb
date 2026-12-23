# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The files of the Arena's studies" do
  def lines(study)
    get "/alpha-arena/#{study}.csv"
    CSV.parse(response.body, headers: true).map(&:to_h)
  end

  def dataset
    response.parsed_body.css("script[type='application/ld+json']").map { |script| JSON.parse(script.text) }
            .find { |data| data["@type"] == "Dataset" }
  end

  it "gives each test with and without a stop, strategies in the pages' order", :aggregate_failures do
    allow(Arena::ExitLimitResult).to receive(:examples)
      .and_return(%w[golden_cross breakout].map { |key| Arena::Example.find(key, "SPY") })
    create(:arena_exit_limit_result, :with_limits, example_key: "breakout", final_value: 117_450.25)
    create(:arena_exit_limit_result, :with_limits, example_key: "golden_cross")

    expect(lines("stop-loss").size).to eq(14)
    expect(lines("stop-loss").pluck("strategy").uniq).to eq(["Golden cross", "Breakout"])
    expect(lines("stop-loss")[7..8]).to eq(
      [{ "strategy" => "Breakout", "symbol" => "SPY", "stop_loss_pct" => nil, "trailing_stop_pct" => nil,
         "worst_drop_pct" => "-30.0", "from" => "2016-12-21", "to" => "2026-12-21", "start_amount" => "100000",
         "final_amount" => "117450.25" },
       { "strategy" => "Breakout", "symbol" => "SPY", "stop_loss_pct" => "5", "trailing_stop_pct" => nil,
         "worst_drop_pct" => "-30.0", "from" => "2016-12-21", "to" => "2026-12-21", "start_amount" => "100000",
         "final_amount" => "117450.25" }]
    )
    expect(response.headers).to include("Content-Type" => "text/csv", "Cache-Control" => "max-age=3600, public")
    expect(response.headers["Content-Disposition"]).to include('attachment; filename="stop-loss-tests.csv"')
  end

  it "gives each number tested, and leaves out a removed asset", :aggregate_failures do
    create(:arena_setting_result, :with_moves, moved: [100_000, 220_000, 190_000, 180_000])
    create(:arena_setting_result, example_symbol: "KO")

    expect(lines("indicator-settings").map { |line| line.values_at("number", "usual_value", "tested_value", "change_pct", "final_amount") })
      .to eq([[nil, nil, nil, nil, "200000.0"], %w[period 200 160 -20 100000.0], %w[period 200 180 -10 220000.0],
              %w[period 200 220 10 190000.0], %w[period 200 240 20 180000.0]])
    expect(lines("indicator-settings").first).to include("strategy" => "200-day average", "symbol" => "SPY")
  end

  it "gives each test on a single asset with its record and what holding made", :aggregate_failures do
    create(:arena_backtest, :example, :often_right, example_key: "breakout", example_symbol: "SPY")
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "QQQ")
    create(:arena_backtest, :example, example_key: "golden_cross")

    expect(lines("single-asset").map { |line| line.values_at("strategy", "symbol", "winning_trades") })
      .to eq([["Golden cross", "QQQ", nil], %w[Breakout SPY 9]])
    expect(lines("single-asset").last).to include(
      "closed_trades" => "10", "average_win_pct" => "1.5", "average_loss_pct" => "-8.0", "days_invested_pct" => "20.0",
      "trading_costs" => "120.0", "worst_drop_pct" => "-20.0", "holding_worst_drop_pct" => "-30.0",
      "holding_final_amount" => "105000.0", "from" => "2025-03-03", "to" => "2025-04-30", "final_amount" => "112000.0"
    )
  end

  it "is the same file for everyone, as one copy is kept for all", :aggregate_failures do
    create(:arena_setting_result, :with_moves)
    sign_in create(:user)
    get "/watchlist"
    get "/alpha-arena/indicator-settings.csv", headers: { "Accept-Language" => "fr" }

    expect(response.body).to include("200-day average")
    expect(response.headers["Set-Cookie"]).to be_blank
  end

  it "waits for a first result, and knows no other study", :aggregate_failures do
    get "/alpha-arena/stop-loss.csv"
    expect(response).to have_http_status(:not_found)
    expect(response.headers["Cache-Control"]).not_to include("public")
    expect(Rails.application.routes.recognize_path("/alpha-arena/examples.csv")).not_to include(controller: "arena/study_files")
  end

  it "is linked and described beside the strategies' tests, in both languages", :aggregate_failures do
    %w[golden_cross breakout].each { |key| create(:arena_backtest, :example, example_key: key, example_symbol: "SPY") }

    ["", "/fr"].each do |locale|
      get "#{locale}/alpha-arena/examples"

      expect(response.parsed_body.at("a[href='/alpha-arena/single-asset.csv']")).to be_present
      expect(dataset).to include("temporalCoverage" => "2025-03-03/2025-04-30")
      expect(dataset["distribution"].sole["contentUrl"]).to end_with("/alpha-arena/single-asset.csv")
    end
  end

  it "is linked and described on each study's page, in both languages", :aggregate_failures do
    create(:arena_setting_result, :with_moves)
    create(:arena_exit_limit_result, :with_limits)
    allow(Arena::SettingResult).to receive(:examples).and_return([Arena::Example.find("200_day_average", "SPY")])
    allow(Arena::ExitLimitResult).to receive(:examples).and_return([Arena::Example.find("golden_cross", "SPY")])

    allow(Arena::StockResult).to receive(:stocks).and_return([:one])
    Arena::StockResult.strategies.each { |key| create(:arena_stock_result, example_key: key, starts_on: Date.new(2016, 12, 21)) }

    %w[stop-loss indicator-settings buy-and-hold].product(["", "/fr"]).each do |study, locale|
      get "#{locale}/alpha-arena/#{study}"

      expect(response.parsed_body.at("a[href='/alpha-arena/#{study}.csv']")).to be_present
      expect(dataset).to include("temporalCoverage" => "2016-12-21/2026-12-21")
      expect(dataset["name"]).to start_with(locale.empty? ? "Trading strategies backtested" : "Stratégies de trading testées")
      expect(dataset["description"].length).to be_between(50, 5000)
      expect(dataset["distribution"].sole["contentUrl"]).to end_with("/alpha-arena/#{study}.csv")
    end
  end
end
