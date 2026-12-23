# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Today's signals of the tested strategies" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to Time.utc(2025, 5, 1, 12)
    create(:arena_backtest, :example, example_symbol: "SPY", sides: { "2025-04-30" => "buy" })
    create(:arena_backtest, :example, example_symbol: "QQQ")
  end

  it "opens from the tested strategies and leads to the test behind a signal", :aggregate_failures do
    visit "/alpha-arena/examples"
    click_link "Trading signals today: which strategies are invested?"

    expect(page).to have_current_path("/alpha-arena/signals")
    within("[aria-label='Latest signals']") { click_link "Golden cross" }
    expect(page).to have_current_path("/alpha-arena/examples/golden-cross/spy")
    expect(page).to have_text("this strategy was invested, after buying on Apr 30, 2025.")
  end
end
