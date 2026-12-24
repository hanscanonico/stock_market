# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The footer's language link", :js do
  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(create(:stock, symbol: "AAPL", name: "Apple Inc."), [Date.new(2024, 3, 1), Date.new(2024, 4, 15)]) { { close: 100.0 } }
    create(:crypto, symbol: "BTC-USD", name: "Bitcoin")
  end

  def french_address = find_link("Version française")[:href]

  it "keeps the category chosen on the list, and follows Back", :aggregate_failures do
    visit instruments_path
    wait_for_turbo { click_link "Crypto" }
    wait_for_turbo { click_link "Stocks" }
    expect(french_address).to end_with("/fr/instruments?category=stock")

    wait_for_turbo { page.go_back }
    expect(french_address).to end_with("/fr/instruments?category=crypto")

    wait_for_turbo { page.go_back }
    expect(french_address).to end_with("/fr/instruments")
  end

  it "leads to the simulation on screen", :aggregate_failures do
    visit investment_simulations_path(asset_symbol: "AAPL", amount: 100, start_date: "2024-03-01", end_date: "2024-04-15")
    fill_in "amount", with: "250"
    wait_for_turbo { click_button "Calculate" }
    click_link "Version française"

    expect(page).to have_current_path(%r{\A/fr/investment_simulations\?.*amount=250})
  end

  it "takes no query to a guide's twin", :aggregate_failures do
    visit support_path
    wait_for_turbo { page.execute_script("Turbo.visit('#{article_path('bitcoin-halving', utm_source: 'newsletter')}')") }

    expect(page).to have_current_path(/utm_source=newsletter/)
    expect(french_address).to end_with("/fr/articles/halving-bitcoin")
  end
end
