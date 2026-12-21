# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Text contrast", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:dates) { (3.weeks.ago.to_date..Time.zone.yesterday).select(&:on_weekday?) }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, dates) { |_date, i| { close: 150.0 + i } }
  end

  # The surface is the nearest ancestor that paints a background.
  def contrast_of(selector)
    text, surface = page.evaluate_script(<<~JS)
      (() => {
        const channels = (color) => color.match(/[\\d.]+/g).map(Number)
        const text = document.querySelector("#{selector}")
        let surface = text
        while (channels(getComputedStyle(surface).backgroundColor)[3] === 0) surface = surface.parentElement
        return [getComputedStyle(text).color, getComputedStyle(surface).backgroundColor].map((c) => channels(c).slice(0, 3))
      })()
    JS
    ColorContrast.ratio(text, surface)
  end

  it "keeps the smallest text readable on the page and in the footer", :aggregate_failures do
    visit instrument_path(symbol: stock.symbol)

    expect(page).to have_css(".asset-price-meta")
    expect(contrast_of(".asset-price-meta")).to be >= ColorContrast::AA_TEXT
    expect(contrast_of(".footer-copyright")).to be >= ColorContrast::AA_TEXT
  end

  it "keeps the closing date readable on the asset table" do
    visit root_path

    expect(page).to have_css(".asset-table-price-date")
    expect(contrast_of(".asset-table-price-date")).to be >= ColorContrast::AA_TEXT
  end
end
