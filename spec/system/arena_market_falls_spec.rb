# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Strategies when the market falls" do
  before do
    driven_by(:rack_test)
    days = %w[2025-03-03 2025-03-10 2025-04-30]
    create(:arena_backtest, :example, example_symbol: "SPY", equity: days.zip([100_000.0, 90_000.0, 95_000.0]),
                                      benchmark: days.zip([100_000.0, 70_000.0, 101_000.0]))
  end

  it "opens from the tested strategies and leads to a test of one's own", :aggregate_failures do
    visit "/alpha-arena/examples"
    click_link "Do trading strategies protect you when the market falls?"

    expect(page).to have_current_path("/alpha-arena/market-falls")
    expect(page).to have_text("the strategies lost less than holding in 1 of 1 cases.")
    expect(page).to have_link("Test your strategy", href: "/alpha-arena/backtests/new")
  end
end
