# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The index in the header", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 16)
    index = create(:index, symbol: "^GSPC", name: "S&P 500")
    seed_asset_values(index, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, i| { close: 100 + i } }
    index.refresh_price_cache!
    publish(live_quote("^GSPC", price: 102.0, previous_close: 101.0))
    accept_cookie_consent
  end

  after { clear_emulated_width }

  def come_back_to_the_page = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  it "follows the price from page to page, and leads to the day's markets", :aggregate_failures do
    visit articles_path
    expect(page).to have_css(".navbar-index-link", text: "S&P 500 102.00 +0.99% Live", normalize_ws: true)
    expect(page).to have_css("footer .live-pause", text: "Pause updates")

    page.execute_script("document.querySelector('.navbar-index').dataset.first = 'yes'")
    publish(live_quote("^GSPC", price: 103.0, previous_close: 101.0, at: 1.minute.from_now))
    within("#navbar-links") { click_link "Market stats" }
    expect(page).to have_css("h1", text: I18n.t("market_statistics.title"))
    expect(page).to have_css(".navbar-index[data-first=yes] .navbar-index-price", text: "103.00")

    publish(live_quote("^GSPC", price: 104.0, previous_close: 101.0, at: 2.minutes.from_now))
    come_back_to_the_page
    expect(page).to have_css(".navbar-index-price", text: "104.00")

    find(".navbar-index-link").click
    expect(page).to have_current_path(current_markets_path)
    expect(page).to have_no_css(".navbar-index")
  end

  it "stays empty if the site can't answer, and asks again later", :aggregate_failures do
    failures = [true]
    allow(LiveQuotes::HeaderIndex).to receive(:build).and_wrap_original do |build|
      failures.pop ? raise(ActiveRecord::RecordNotFound) : build.call
    end
    visit current_markets_path
    page.execute_script(<<~JS)
      const later = window.setTimeout
      window.setTimeout = (run, wait) => wait === 60000 ? (window.askAgain = run) : later(run, wait)
    JS
    within("#navbar-links") { click_link "Market stats" }
    expect(page).to have_css(".navbar-index[complete]", visible: :all)
    expect(find(".navbar-index", visible: :all).text(:all)).to eq("")

    page.execute_script("window.askAgain()")
    expect(page).to have_css(".navbar-index-price", text: "102.00")
  end

  [390, 1000].each do |width|
    it "asks for nothing at #{width} px, where it has no room", :aggregate_failures do
      emulate_width(width)
      visit articles_path

      expect(page).to have_css("h1").and have_css("footer .live-pause", visible: :hidden)
      expect(page).to have_css("turbo-frame.navbar-index:not([complete])", visible: :hidden)
      expect(page).to have_no_css(".navbar-index-link", visible: :all, wait: 1)
    end
  end
end
