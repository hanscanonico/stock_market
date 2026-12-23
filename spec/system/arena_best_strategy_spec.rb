# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The best trading strategy" do
  before do
    driven_by(:rack_test)
    %w[SPY QQQ GLD].product(%w[golden_cross breakout rsi_2 rsi_30_70]).each do |symbol, key|
      create(:arena_backtest, :example, example_key: key, example_symbol: symbol)
    end
  end

  it "opens from the tested strategies and leads to a test of one's own", :aggregate_failures do
    visit "/alpha-arena/examples"
    click_link "Which trading strategy works best?"

    expect(page).to have_current_path("/alpha-arena/best-strategy")
    expect(page).to have_css("h1", text: "Which trading strategy works best?")
    expect(page).to have_link("Test your strategy", href: "/alpha-arena/backtests/new")
  end
end
