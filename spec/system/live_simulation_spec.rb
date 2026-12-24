# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A simulation while the price moves", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    driven_by(:selenium_chrome_headless)
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple", currency: "USD"), Array.new(4) { |i| Date.new(2026, 9, 22) >> i }) { { close: 100 } }
  end

  it "follows it from the form's answer on", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2026-09-22")
    expect(page).to have_css("#simulation_figures", text: "$400.00")

    fill_in "amount", with: 200
    click_button "Calculate"
    expect(page).to have_css("#simulation_figures", text: "$800.00")

    publish(live_quote("AAPL", price: 150.0))
    expect(page).to have_css("#simulation_figures", text: "$1,200.00")
    expect(page).to have_css("#simulation_final_price", text: "$150.00")
    expect(page).to have_css("#simulation_figures .result-card.positive", count: 2)
  end
end
