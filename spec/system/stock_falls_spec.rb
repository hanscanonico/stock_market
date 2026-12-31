# frozen_string_literal: true

require "rails_helper"

RSpec.describe "When stocks fall" do
  before do
    changes = [-6, 2, -8, 3]
    seed_market(:etf, "SPY", *changes, open_month: true)
    seed_market(:etf, "GLD", 1, 1, -2, 4)
    seed_market(:etf, "TLT", 3, 1, 0.04, 4)
    seed_market(:index, "^FCHI", *([-1] * 40))
  end

  def seed_market(type, symbol, *changes, open_month: false)
    closes = changes.reduce([100.0]) { |all, change| all << (all.last * (1 + (change / 100.0))) }
    bars = closes.each_with_index.to_h { |close, i| [(Date.new(2004, 11, 1) >> i).end_of_month, close] }
    bars[bars.keys.last + 3] = closes.last if open_month
    seed_asset_values(create(type, symbol: symbol), bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  end

  def rows(table) = all("table")[table].all("tbody tr, tfoot tr").map { |row| row.all("th, td").map(&:text).join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and shows what each market did in those months", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "When stocks fall" }

      expect(page).to have_text("Up to the end of March 2005.")
      expect(page).to have_text("This happened 2 times. Gold rose in 1 of 2, long US Treasuries in 1 of 2 and bitcoin, whose prices start in 2014, in 0 of 0.")
      expect(rows(0)).to eq(["Feb 2005 | −8.0 | +0.0 | −2.0 | — | — | −1.0", "Dec 2004 | −6.0 | +3.0 | +1.0 | — | — | −1.0", "Rose |  | 1 of 2 | 1 of 2 | 0 of 0 | 0 of 0 | 0 of 2"])
      expect(rows(1).first).to eq("Bonds | — | — | — | —")
    end

    it "draws the average change of each market that had prices in those months", :aggregate_failures do
      visit "/when-stocks-fall"

      expect(small_chart).to include(label: "Average change in the months when US stocks fell 5% or more",
                                     names: ["US stocks", "Bonds", "Gold", "CAC 40"])
      expect(small_chart[:readings].flatten).to eq(["US stocks · −7.0%", "Bonds · +1.5% · rose in 1 of 2",
                                                    "Gold · −0.5% · rose in 1 of 2", "CAC 40 · −1.0% · rose in 0 of 2"])
    end

    it "says how many of those months bitcoin has prices for", :aggregate_failures do
      visit "/when-stocks-fall"
      expect(page).to have_no_text("Bitcoin's average covers")

      dates = [Date.new(2005, 1, 31), Date.new(2005, 2, 28)]
      seed_asset_values(create(:crypto, symbol: "BTC-USD"), dates) { |_date, i| { open: 100, close: 100 - (i * 10) } }
      visit "/when-stocks-fall"
      expect(page).to have_text("Bitcoin's average covers only 1 of these 2 months, as its prices start in 2014.")
      expect(small_chart[:readings].flatten).to include("Bitcoin · −10.0% · rose in 0 of 1")
    end

    it "draws nothing without any fall" do
      Asset.destroy_all
      seed_market(:etf, "SPY", 1, 2, open_month: true)
      %w[GLD TLT].each { |symbol| seed_market(:etf, symbol, 1, 1) }
      visit "/when-stocks-fall"

      expect(page).to have_no_css(".small-chart")
    end

    it "opens from the guide on diversification, in French" do
      visit "/fr/articles/allocation-d-actifs-diversification"
      click_link "ce qu'ont fait l'or, les obligations et le bitcoin"

      expect(page).to have_current_path("/fr/when-stocks-fall")
      expect(rows(0).last).to eq("En hausse |  | 1 sur 2 | 1 sur 2 | 0 sur 0 | 0 sur 0 | 0 sur 2")
    end

    it "explains itself before the first prices arrive" do
      Asset.destroy_all
      visit "/when-stocks-fall"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a phone", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "fits the page and scrolls the first table inside its frame", :aggregate_failures do
      emulate_width(320)
      visit "/fr/when-stocks-fall"

      expect(page).to have_css("tbody tr", count: 7)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth > e.clientWidth)(document.querySelector('.period-table-container'))")).to be(true)
    end

    it "names every column of the chart, without one name on another", :aggregate_failures do
      emulate_width(320)
      fitting = Array.new(4) { ["visible", true] }
      boxes = "[...document.querySelectorAll('.small-chart-names span')].map(e => [getComputedStyle(e).visibility, e.scrollWidth <= e.clientWidth])"

      %w[/when-stocks-fall /fr/when-stocks-fall].each do |page_path|
        visit page_path
        expect(page.evaluate_script(boxes)).to eq(fitting), page_path
      end
    end

    it "shows every column at 390 px", :aggregate_failures do
      emulate_width(390)

      %w[/when-stocks-fall /fr/when-stocks-fall].each do |page_path|
        visit page_path
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)"))
          .to eq([0, 0]), page_path
      end
    end
  end
end
