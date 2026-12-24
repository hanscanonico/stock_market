# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The periods above an instrument's chart", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:last_close) { Date.new(2026, 12, 22) }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    stock = create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD")
    seed_asset_values(stock, ((last_close - 800)..last_close).to_a) { |_date, day| { close: 100.0 + day } }
  end

  def first_day
    page.evaluate_script("#{PriceChartDatasets::CHART_JS}?.data.labels[0]")
  end

  def expect_period(label, from:)
    expect(page).to have_css(".returns-cell[aria-current]", text: label, count: 1)
    eventually(eq(from)) { first_day }
  end

  it "draw one's choice at its own address, and keep the focus on it", :aggregate_failures do
    visit instrument_path("AAPL")
    expect_period("1Y", from: "2025-12-23")

    wait_for_turbo { find_link("live_return_3m").send_keys(:enter) }
    expect(page).to have_current_path(instrument_path("AAPL", range: "3m"))
    expect(page).to have_css("#live_return_3m:focus")
    expect_period("3M", from: "2026-09-23")

    wait_for_turbo { page.go_back }
    expect(page).to have_current_path(instrument_path("AAPL"))
    expect_period("1Y", from: "2025-12-23")
  end

  it "keep their mark as the price moves", :aggregate_failures do
    visit instrument_path("AAPL", range: "1m")
    expect(page).to have_css("#live_return_1w", text: "+0.67%")

    publish(live_quote("AAPL", price: 990.0, previous_close: 900.0))
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_css("#live_return_1w", text: "+10.74%")
    expect(page).to have_css("#live_return_1m[aria-current]")
  end

  it "leave the dates and the comparison folded under the chart until they are used", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_no_field("start_date")

    open_chart_settings
    fill_in "start_date", with: Date.new(2026, 12, 1)
    wait_for_turbo { click_button "Apply" }
    expect(page).to have_field("start_date", with: "2026-12-01")
    expect(page).to have_no_css(".returns-cell[aria-current]")

    wait_for_turbo { click_link "live_return_1y" }
    expect(page).to have_no_field("start_date")
    expect_period("1Y", from: "2025-12-23")
  end
end
