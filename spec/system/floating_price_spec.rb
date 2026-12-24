# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The floating window of a price", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 22))
    publish(live_quote("AAPL", price: 102.5, points: [30, 20, 10].map { |ago| [ago.minutes.ago.to_i, 100 + (ago / 10)] }))
  end

  def open_floating_window = window_opened_by { click_button "Floating window" }

  def refresh_out_of_sight
    page.execute_script(<<~JS)
      Object.defineProperty(document, "hidden", { value: true, configurable: true })
      document.dispatchEvent(new Event("visibilitychange"))
    JS
  end

  it "shows the price, its change and the day, and follows them while the page is out of sight", :aggregate_failures do
    visit instrument_path("AAPL")
    floating = open_floating_window
    within_window(floating) do
      expect(page.text.squish).to match(/\AApple \$102\.50 Live · Dec 23, 2026, 12:00 PM in New York ▲ \+2\.50%\z/)
      expect(page).to have_css(".day-chart-line", visible: :all)
    end

    travel(1.second)
    publish(live_quote("AAPL", price: 97.25))
    refresh_out_of_sight
    within_window(floating) { expect(page).to have_css(".asset-price", text: "$97.25").and have_text("▼ -2.75%") }
  end

  it "closes with its page", :aggregate_failures do
    visit instrument_path("AAPL")
    floating = open_floating_window
    click_link "Articles", match: :first

    expect(page).to have_no_css("#live_quote")
    expect(floating).to be_closed
  end

  it "isn't offered by a browser without such windows", :aggregate_failures do
    without = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: "delete window.documentPictureInPicture")
    visit instrument_path("AAPL")

    expect(page).to have_css(".asset-price", text: "$102.50").and have_no_button("Floating window")
    expect(page).to have_css(".floating-price-button", visible: :hidden)
  ensure
    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", **without.symbolize_keys)
  end

  it "isn't offered beside a daily close, with live prices switched off" do
    Flipper.disable(:live_quotes)
    visit instrument_path("AAPL")

    expect(page).to have_no_css(".floating-price-button", visible: :all)
  end
end
