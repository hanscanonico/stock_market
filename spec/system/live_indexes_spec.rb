# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An index at its current price", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    driven_by(:selenium_chrome_headless)
    travel_to(Time.utc(2026, 12, 23, 17))
  end

  it "moves above its history while the page is open", :aggregate_failures do
    dates = Array.new(20) { |i| Date.current - 1 - (i * 25) }.reverse
    seed_asset_values(create(:index, symbol: "^GSPC", name: "S&P 500"), dates) { |_date, i| { close: i == 18 ? 200 : 100 + i } }
    visit "/record-highs"
    expect(page).to have_css("[id^=index_now_]", text: "40.5% below the record close")

    publish(live_quote("^GSPC", price: 202.0, previous_close: 119.0))
    expect(page).to have_css("[id^=index_now_]", text: "1.0% above the record close").and have_css("[id^=index_now_]", text: "202.00")
    expect(page).to have_text("Highest close: 200.00, on")
  end
end
