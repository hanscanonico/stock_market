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

  # Two, as the first may have left before.
  def asks_again?
    asked = page.evaluate_script("window.questions")
    page.document.synchronize { page.evaluate_script("window.questions") >= asked + 2 || raise(Capybara::ExpectationNotMet) }
  rescue Capybara::ExpectationNotMet
    false
  end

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

  it "dates the price of a day that is over", :aggregate_failures do
    travel_to(Time.utc(2026, 12, 26, 12))
    Asset.find_by_symbol("AAPL").update!(current_price_date: Date.new(2026, 12, 24), daily_change_percent: 1.5)
    visit instrument_path("AAPL")

    within_window(open_floating_window) do
      expect(page.text.squish).to eq("Apple $100.00 Daily close, Dec 24, 2026 · may be delayed ▲ +1.50%")
    end
  end

  it "shows the last trade outside the session" do
    travel_to(Time.utc(2026, 12, 23, 22))
    publish(live_quote("AAPL", price: 102.5, at: 1.hour.ago, opens_at: 7.hours.ago, closes_at: 1.hour.ago,
                               extended: extended_hours(:after, at: 1.minute.ago, price: 103.0)))
    visit instrument_path("AAPL")

    within_window(open_floating_window) { expect(page).to have_css(".extended-hours", text: "After hours $103.00") }
  end

  it "gives the price in the title an hour from the moment it is closed", :aggregate_failures do
    visit instrument_path("AAPL")
    floating = open_floating_window
    page.execute_script("const wait = window.setTimeout; window.setTimeout = (run, ms) => wait(run, ms / 100)")
    refresh_out_of_sight
    page.execute_script("const now = Date.now; Date.now = () => now() + 3_600_000; window.questions = 0")
    page.execute_script("const ask = window.fetch; window.fetch = (...all) => { window.questions++; return ask(...all) }")
    expect(asks_again?).to be(true)

    floating.close
    expect(asks_again?).to be(true)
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
