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

  # The scroll is smooth: a card crosses the right place on its way to a wrong one, so wait until it stops.
  def space_under_the_navbar(selector)
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      let last = -1, still = 0
      const timer = setInterval(() => {
        still = window.scrollY > 0 && window.scrollY === last ? still + 1 : 0
        last = window.scrollY
        if (still < 5) return
        clearInterval(timer)
        done(document.querySelector("#{selector}").getBoundingClientRect().top -
             document.querySelector(".navbar").getBoundingClientRect().bottom)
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
