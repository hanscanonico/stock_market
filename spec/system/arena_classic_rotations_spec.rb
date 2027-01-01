# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — well-known rotations", :js do
  before do
    days = [Date.new(2006, 5, 31), Date.new(2007, 5, 31), Date.new(2007, 6, 1), Date.new(2025, 4, 30)]
    %w[SPY EFA AGG].each { |symbol| seed_asset_values(create(:etf, symbol: symbol, name: "Fund #{symbol}"), days) }
    %w[dual_momentum sector_rotation].each { |id| create(:arena_backtest, :classic, example_key: id) }
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
  end

  it "leads from the comparison to one of them, then to the form filled with its settings", :aggregate_failures do
    visit arena_rotations_path
    click_link "Dual momentum"
    expect(page).to have_css("h1", text: "Dual momentum, tested on real prices")

    expect(find_link("Change this rotation")[:href]).to end_with("#rules")
    click_link "Change this rotation"
    expect(page).to have_field("Start date", with: "2007-06-01").and have_select("Choose again", selected: "Every month")
    expect(page).to have_field("Maximum holdings", with: "1").and have_field("Months to look back", with: "12")
    expect(all("#config_rotation_symbols + .ts-wrapper .item").map(&:text)).to contain_exactly(/EFA/, /SPY/)
    expect(page).to have_css("#config_refuge + .ts-wrapper .item", text: "AGG")
  end
end
