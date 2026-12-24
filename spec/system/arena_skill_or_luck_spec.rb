# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Trading strategies against random dates" do
  before do
    driven_by(:rack_test)
    %w[golden_cross rsi_30_70 breakout macd_crossover].product(%w[SPY QQQ GLD TLT BTC-USD]).each_with_index do |(key, symbol), index|
      create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: symbol, random_beaten_pct: index * 5,
                                                      random_low_value: 90_000, random_median_value: 104_000, random_high_value: 120_000)
    end
  end

  it "opens from the tested strategies, and leads to a test and to a test of one's own", :aggregate_failures do
    visit "/alpha-arena/examples"
    click_link "Do trading strategies pick better days than chance?"

    expect(page).to have_current_path("/alpha-arena/skill-or-luck")
    expect(page).to have_link("Test your strategy", href: "/alpha-arena/backtests/new")

    click_link "MACD crossover on Bitcoin", match: :first
    expect(page).to have_css("h2", text: "Skill or luck?").and have_text("did better in 95% of cases")
  end
end
