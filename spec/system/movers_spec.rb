# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Market movers" do
  let(:session) { Date.new(2026, 12, 18) }

  before { driven_by(:rack_test) }

  def stock_moving(symbol, name, from:, to:, year_ago: 100.0)
    closes = [year_ago, from, to]
    seed_asset_values(create(:stock, symbol: symbol, name: name), [session - 360, session - 1, session]) do |_date, i|
      { close: closes[i] }
    end
  end

  context "with a priced session" do
    before do
      stock_moving("NVDA", "Nvidia", from: 100.0, to: 105.0)
      stock_moving("AAPL", "Apple Inc.", from: 100.0, to: 110.0, year_ago: 200.0)
      stock_moving("NKE", "Nike", from: 100.0, to: 93.0)
    end

    it "opens from the home page and ranks the session's moves", :aggregate_failures do
      visit root_path
      within(".home-hero") { click_link "Market movers" }

      expect(page).to have_current_path(movers_path)
      expect(page).to have_text("US stocks at the close of Dec 18, 2026")
      within("#gainers") { expect(all("tbody tr").map { |row| row.text.squish }).to match([/AAPL.*\+10\.00%/, /NVDA.*\+5\.00%/]) }
      within("#losers") { expect(all("tbody tr").map { |row| row.text.squish }).to match([/NKE.*-7\.00%/]) }
    end

    it "lists new highs and lows and says how many there are", :aggregate_failures do
      visit movers_path

      within("#highs") do
        expect(page).to have_text("1 stock closed at a new high.")
        expect(page).to have_css("tbody tr", count: 1, text: "NVDA")
      end
      within("#lows") { expect(page).to have_css("tbody tr", count: 1, text: "NKE") }
    end

    it "leads to the stock's page" do
      visit movers_path
      within("#gainers") { click_link "AAPL" }

      expect(page).to have_current_path(instrument_path("AAPL"))
    end

    it "reads in French", :aggregate_failures do
      visit "/fr/movers"

      expect(page).to have_css("h1", text: "Palmarès des actions américaines")
      within("#losers") { expect(page).to have_text("1 action en baisse.") }
    end
  end

  context "with a phone", :js do
    let(:hidden_widths) do
      page.evaluate_script("[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)")
    end

    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      stock_moving("GOOGL", "Charles River Laboratories International Inc.", from: 1000.0, to: 1234.56)
      stock_moving("CMCSA", "Biopharmaceuticals Telecommunications", from: 2000.0, to: 1234.56, year_ago: 3000.0)
    end

    after { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") }

    it "shows every column of the four tables whole", :aggregate_failures do
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 360, height: 800,
                                                                            deviceScaleFactor: 1, mobile: true)
      visit "/fr/movers"

      expect(page).to have_css("#highs .positive", text: "+23,46 %").and have_css("#lows .negative", text: "-38,27 %")
      expect(hidden_widths).to eq([0, 0, 0, 0])
    end
  end

  it "counts every stock, and says so once a list stops at the first ten", :aggregate_failures do
    11.times { |i| stock_moving("UP#{i}", "Riser #{i}", from: 100.0, to: 101.0 + i) }
    10.times { |i| stock_moving("DN#{i}", "Faller #{i}", from: 100.0, to: 99.0 - i) }
    visit movers_path

    within("#gainers") { expect(page).to have_text("11 stocks rose. Showing the first 10.").and have_css("tbody tr", count: 10) }
    within("#losers") { expect(page).to have_text("10 stocks fell.").and have_no_text("Showing").and have_css("tbody tr", count: 10) }
  end

  it "says which lists are empty" do
    stock_moving("AAPL", "Apple Inc.", from: 100.0, to: 110.0, year_ago: 200.0)
    visit movers_path

    within("#losers") { expect(page).to have_text("No stock fell in this session.").and have_no_css("table") }
  end

  it "explains itself before the first prices arrive" do
    visit movers_path

    expect(page).to have_text("No closing prices yet.")
  end
end
