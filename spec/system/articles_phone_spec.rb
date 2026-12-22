# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides on a phone", :js do
  before { accept_cookie_consent }

  # Selenium reuses one browser across examples, so the viewport must not leak.
  after { clear_emulated_width }

  def overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")

  it "fit a 320 px screen, even with the longest button", :aggregate_failures do
    emulate_width(320)

    %w[/articles/nasdaq-100-historical-returns /fr/articles/performance-nasdaq-100-historique].each do |path|
      visit path

      expect(page).to have_css(".article-cta .btn")
      expect(overflow).to eq(0), path
    end
  end

  it "show the whole table of the VIX by year on a 320 px screen", :aggregate_failures do
    dates = (Date.new(2025, 11, 3)..Date.new(2026, 1, 30)).select(&:on_weekday?)
    { "^VIX" => 20, "^GSPC" => 5_000 }.each do |symbol, close|
      seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { close: close + (i.even? ? close / 20 : 0) } }
    end
    emulate_width(320)

    %w[/articles/vix-volatility-index /fr/articles/indice-vix-volatilite].each do |path|
      visit path

      expect(page).to have_css(".article-table-wrap[role=region] tbody tr", count: 2)
      hidden = "(({ scrollWidth, clientWidth }) => scrollWidth - clientWidth)(document.querySelector('.article-table-wrap[role=region]'))"
      expect(page.evaluate_script(hidden)).to eq(0), path
    end
  end
end
