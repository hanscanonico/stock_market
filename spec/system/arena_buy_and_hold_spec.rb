# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Trading strategies next to buy and hold" do
  before do
    driven_by(:rack_test)
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY")
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")
    allow(Arena::StockResult).to receive(:stocks).and_return(Asset.where(symbol: "SPY"))
    Arena::StockResult.strategies.each { |key| create(:arena_stock_result, example_key: key) }
  end

  it "opens from the Arena's front page and leads to a strategy, then to a test of one's own", :aggregate_failures do
    visit "/alpha-arena"
    click_link "Do trading strategies beat buy and hold?"
    expect(page).to have_current_path("/alpha-arena/buy-and-hold")

    click_link "Test your strategy"
    expect(page).to have_current_path("/alpha-arena/backtests/new")
  end
end
