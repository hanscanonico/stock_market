# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — classic portfolios", :js do
  before do
    days = [Date.new(2007, 5, 31), Date.new(2007, 6, 1), Date.new(2025, 4, 30)]
    %w[VTI BND TLT GLD BIL].each { |symbol| seed_asset_values(create(:etf, symbol: symbol, name: "Fund #{symbol}"), days) }
    %w[sixty_forty permanent].each { |id| create(:arena_backtest, :classic, example_key: id) }
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
  end

  it "leads from the comparison to one of them, then to the form filled with its mix", :aggregate_failures do
    visit arena_portfolios_path
    click_link "Permanent portfolio"
    expect(page).to have_css("h1", text: "The permanent portfolio, tested on real prices")

    expect(find_link("Change this portfolio")[:href]).to end_with("#rules")
    click_link "Change this portfolio"
    expect(page).to have_field("Start date", with: "2007-06-01").and have_select("Rebalance", selected: "Every year")
    expect((1..4).map { |row| find_field("Percentage of asset #{row}").value }).to all(eq("25"))
    expect(page).to have_css("[data-mix-total-target=total]", text: "Total: 100%.")
  end
end
