# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Screener before a first scan", :js do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.utc(2026, 12, 19, 9))
    dates = Array.new(40) { |i| Date.new(2026, 12, 18) - (39 - i) }
    seed_asset_values(create(:stock, symbol: "DOWN", name: "Down Inc."), dates) { |_date, i| { close: 100.0 - i } }
    login_as(create(:user), scope: :user)
    accept_cookie_consent
  end

  after { clear_emulated_width }

  it "opens a ready-made list as a page, not in its place", :aggregate_failures do
    visit screeners_path
    click_link "Oversold stocks: RSI below 30"

    expect(page).to have_css("h1", text: "Oversold stocks: RSI below 30")
    expect(page).to have_current_path("/screeners/oversold-stocks")
  end

  it "puts the matches of a scan in place of the lists", :aggregate_failures do
    visit screeners_path
    expect(page).to have_css("#oversold tbody tr", text: "DOWN")

    select "Relative Strength Index (RSI)", from: "Indicator"
    select "is below", from: "Condition"
    fill_in "Value", with: 40
    click_button "Scan"

    expect(page).to have_css(".screener-results tbody tr", text: "DOWN").and have_no_css("#oversold")
  end

  [320, 800, 960].each do |width|
    it "shows every column of the lists on a screen of #{width} px", :aggregate_failures do
      emulate_width(width)
      visit screeners_path

      expect(page).to have_css("#oversold tbody tr", text: "DOWN")
      expect(page.evaluate_script("document.querySelector('#oversold .assets-table-container').scrollWidth"))
        .to eq(page.evaluate_script("document.querySelector('#oversold .assets-table-container').clientWidth"))
    end
  end
end
