# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Strategies tested on an asset" do
  before do
    driven_by(:rack_test)
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "AAPL", sides: { "2025-04-01" => "buy" })
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "AAPL")
  end

  it "ranks them on the asset's page and opens each test", :aggregate_failures do
    visit "/instruments/AAPL"

    within(".asset-strategy-tests") do
      expect(page).to have_css("h2", text: "Trading strategies tested on Apple")
      expect(page).to have_text("day by day from Mar 3, 2025 to Apr 30, 2025, trading costs included. 2 of the 2 beat simply holding.")
      expect(find("tr.arena-benchmark-row").text(normalize_ws: true)).to eq("Simply holding $105,000 -30.00%")
      expect(find("tr", text: "Golden cross").text(normalize_ws: true)).to eq("Golden cross holding since Apr 1, 2025 $112,000 -20.00%")
      click_link "Golden cross"
    end
    expect(page).to have_current_path("/alpha-arena/examples/golden-cross/aapl")
    expect(page).to have_text("At the close of Apr 30, 2025, this strategy was invested, after buying on Apr 1, 2025.")
  end

  it "speaks French, and stays away from an asset without tests", :aggregate_failures do
    visit "/fr/instruments/AAPL"
    expect(page).to have_css("h2", text: "Stratégies de trading testées sur Apple")
    expect(page).to have_link("Croix dorée", href: "/fr/alpha-arena/examples/golden-cross/aapl")
    expect(page).to have_text("investie depuis le 1er avril 2025")

    create(:stock, symbol: "IBM")
    visit "/instruments/IBM"
    expect(page).to have_no_css(".asset-strategy-tests")
  end
end
