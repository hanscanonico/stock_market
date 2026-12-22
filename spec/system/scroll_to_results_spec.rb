# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Scrolling to results", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let!(:other_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

  before do
    driven_by(:selenium_chrome_headless)
    [stock, other_stock].each do |asset|
      create(:stock_value, asset: asset, date: Date.new(2024, 3, 1), close: 100.0)
      create(:stock_value, asset: asset, date: Date.new(2024, 4, 15), close: 110.0)
    end
  end

  # The scroll is smooth, and a busy machine makes it pause: wait until the card stays still in its place.
  def space_under_the_navbar(selector)
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      const deadline = Date.now() + #{(Capybara.default_max_wait_time * 1000) - 500}
      let last = -1, still = 0
      const timer = setInterval(() => {
        const space = document.querySelector("#{selector}").getBoundingClientRect().top -
                      document.querySelector(".navbar").getBoundingClientRect().bottom
        still = window.scrollY === last && space >= 0 && space <= 40 ? still + 1 : 0
        last = window.scrollY
        if (still < 5 && Date.now() < deadline) return
        clearInterval(timer)
        done(space)
      }, 50)
    JS
  end

  it "stops with the title of a comparison below the navbar" do
    visit instrument_path(symbol: stock.symbol, compare_with: other_stock.symbol)

    expect(page).to have_css("#comparison_card")
    expect(space_under_the_navbar("#comparison_card")).to be_between(0, 40)
  end

  it "stops with the heading of a simulation below the navbar" do
    visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: "2024-03-01",
                                      end_date: "2024-04-15")

    expect(page).to have_css(".simulation-results-card")
    expect(space_under_the_navbar(".simulation-results-card")).to be_between(0, 40)
  end
end
