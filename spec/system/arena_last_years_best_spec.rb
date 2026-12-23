# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Last year's best strategy" do
  before do
    driven_by(:rack_test)
    days = %w[2022-12-30 2023-12-29 2024-12-31 2026-06-30]
    { "golden_cross" => [100_000.0, 120_000.0, 110_000.0, 115_000.0], "breakout" => [100_000.0, 105_000.0, 111_000.0, 111_000.0] }
      .each do |key, values|
        create(:arena_backtest, :example, example_key: key, example_symbol: "SPY", equity: days.zip(values), benchmark: days.zip(values),
                                          starts_on: Date.new(2022, 12, 30), ends_on: Date.new(2026, 6, 30))
      end
  end

  it "opens from the tested strategies and leads to a test of one's own", :aggregate_failures do
    visit "/alpha-arena/examples"
    click_link "Does last year's best strategy win again?"

    expect(page).to have_current_path("/alpha-arena/last-years-best")
    expect(page).to have_text("In 0 of 1 cases, the strategy that did best on an asset one year came first again the next.")
    expect(page).to have_link("Test your strategy", href: "/alpha-arena/backtests/new")
  end
end
