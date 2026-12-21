# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Investment simulation chart on a phone", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:dates) { (2.years.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) } }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, dates) { |_date, i| { open: 100.0 + i, close: 100.0 + i } }
    page.driver.browser.execute_cdp(
      "Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true
    )
  end

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") }

  it "shows the whole growth chart inside its card" do
    visit investment_simulations_path(asset_symbol: stock.symbol, amount: 100, start_date: 1.year.ago.to_date.to_s)

    expect(page).to have_css(".chart-body canvas")
    chart_fits = page.evaluate_script(<<~JS)
      (() => {
        const container = document.querySelector(".chart-container").getBoundingClientRect()
        const body = document.querySelector(".chart-body").getBoundingClientRect()
        return body.height > 0 && body.bottom <= container.bottom
      })()
    JS
    expect(chart_fits).to be(true)
  end
end
