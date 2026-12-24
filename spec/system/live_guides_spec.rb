# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The latest figures in a guide", :js do
  include_context "with live quotes"

  before do
    { "^VIX" => ["CBOE Volatility Index", 14.4], "^GSPC" => ["S&P 500", 7377.5] }.each do |symbol, (name, close)|
      index = create(:index, symbol: symbol, name: name)
      seed_asset_values(index, [370.days.ago.to_date, 2.days.ago.to_date]) { |_date, i| { close: close + i } }
      index.refresh_price_cache!
    end
  end

  after { clear_emulated_width }

  [["/articles/vix-volatility-index", "23.76", "Close", "Delayed"], ["/fr/articles/indice-vix-volatilite", "23,76", "Clôture", "Différé"]].each do |path, level, closed, delayed|
    it "follow the market on a phone at #{path}, without moving the page", :aggregate_failures do
      emulate_width(320)
      visit path
      expect(page).to have_css("#live_snapshot tbody tr", text: closed, count: 2)
      height = page.evaluate_script("document.querySelector('#live_snapshot').offsetHeight")

      publish(live_quote("^VIX", price: 23.756, at: 16.minutes.ago), live_quote("^GSPC", price: 7101.2))
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      expect(page).to have_css("#live_snapshot tbody tr:first-child td", text: /#{level}\s+#{delayed}/)
      expect(page.evaluate_script("document.querySelector('#live_snapshot').offsetHeight")).to eq(height)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
    end
  end
end
