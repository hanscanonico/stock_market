# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What trading costs take from the tested strategies" do
  before do
    driven_by(:rack_test)
    { "SPY" => 4, "QQQ" => 40 }.each do |symbol, orders|
      test = create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: symbol)
      trade = { side: "buy", executed_on: test.starts_on, cash_delta: -100_000, fee: 100 }
      test.rounds.create!(position: 1, started_on: test.starts_on, status: "open", starting_cash: 100_000, fees_paid: 0,
                          trades_count: orders, trades: [trade] * orders)
    end
  end

  it "opens from the Arena's front page and leads to the test that lost the most", :aggregate_failures do
    visit "/alpha-arena"
    click_link "How much do trading costs take from a strategy?"

    expect(page).to have_current_path("/alpha-arena/trading-costs")
    click_link "Golden cross on the Nasdaq-100 (QQQ)"
    expect(page).to have_current_path("/alpha-arena/examples/golden-cross/qqq")
  end
end
