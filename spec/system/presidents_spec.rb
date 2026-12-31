# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks by president" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    seed("^GSPC", "2009-01-16" => 100, "2010-12-01" => 150, "2017-01-19" => 180, "2018-11-30" => 162, "2021-01-19" => 270,
                  "2022-12-01" => 216, "2025-01-17" => 243, "2026-12-01" => 340.2)
    seed("^FCHI", "2007-05-15" => 100, "2012-05-14" => 50, "2017-05-12" => 80, "2026-12-01" => 120)
  end

  # Flat between two of the given closes, with a session a week, up to the last of them.
  def seed(symbol, closes)
    closes = closes.transform_keys { |day| Date.parse(day) }
    dates = [*closes.keys.first.step(closes.keys.last, 7), *closes.keys].uniq.sort
    close = nil
    seed_asset_values(create(:index, symbol: symbol), dates) { |date, _i| { close: close = closes.fetch(date, close) } }
  end

  def names = all("h2 a").map(&:text)
  def tables = all("table").map { |table| table.all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      travel_to(Date.new(2026, 12, 2))
    end

    it "opens from the list of statistics and compares each president with the current one at the same day", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Stocks by president" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("Donald Trump, in office since Jan 20, 2025: +40.0%, at the close of Dec 1, 2026.")
      expect(page).to have_text("After 680 days in office, the index had done better in 1 of the 3 earlier presidencies that lasted as long.")
      expect(page).to have_text("The index ended higher in 2 of the 3 completed presidencies.")
      expect(page).to have_text("Best change per year of a completed presidency: Donald Trump (+10.7%). Worst: Joe Biden (−2.6%).")
      expect(page).to have_text("The index has held 500 stocks", count: 1).and have_text("Our CAC 40 closes start", count: 1)
      expect(tables.first).to eq(["Donald Trump since 2025, up to Dec 1, 2026 | +40.0 | +19.7 | 0.0 | +40.0", "Joe Biden 2021–2025 | −10.0 | −2.6 | −20.0 | −20.0",
                                  "Donald Trump 2017–2021 | +50.0 | +10.7 | −10.0 | −10.0", "Barack Obama 2009–2017 | +80.0 | +7.6 | 0.0 | +50.0"])
    end

    it "draws the change per year under each president, oldest first", :aggregate_failures do
      visit "/stocks-by-president"

      expect(small_chart[:label]).to eq("The S&P 500's change per year under each president, by the year they took office")
      expect(small_chart[:readings].flatten).to eq(["Barack Obama, 2009–2017 · +7.6%", "Donald Trump, 2017–2021 · +10.7%", "Joe Biden, 2021–2025 · −2.6%",
                                                    "Donald Trump, since 2025 · +19.7%"])
      expect(small_chart[:names]).to eq(%w[2017 2025])
    end

    it "puts the CAC 40 first in French, without a comparison that too few presidents allow", :aggregate_failures do
      visit "/fr/cac-40-elections"
      within("main") { click_link "La Bourse par président" }

      expect(page).to have_current_path("/fr/stocks-by-president")
      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("Emmanuel Macron, en fonction depuis le 14 mai 2017 : +50,0 %, à la clôture du 1er décembre 2026.", normalize_ws: true)
      expect(small_chart[:label]).to start_with("La variation par an du CAC 40 sous chaque président")
      expect(small_chart[:readings].flatten.last.tr("\u00A0\u202F", "  ")).to eq("Emmanuel Macron, depuis 2017 · +4,3 %")
      expect(tables.first).to match([a_string_starting_with("Emmanuel Macron depuis 2017, jusqu'au 1er déc. 2026 | +50,0 | +4,3 |"),
                                     a_string_starting_with("François Hollande 2012–2017 | +60,0 | +9,9 |"),
                                     a_string_starting_with("Nicolas Sarkozy 2007–2012 | −50,0 | −12,9 |")])
    end

    it "calls nobody in office on prices that stopped before the end of a term", :aggregate_failures do
      Assets::Value.where(date: Date.new(2025, 1, 10)..).delete_all
      Assets::Value.joins(:asset).where(assets: { symbol: "^FCHI" }, date: ...Date.new(2012, 5, 1)).delete_all
      visit "/stocks-by-president"

      expect(page).to have_no_text("Joe Biden, in office since")
      expect(tables.first.first).to start_with("Joe Biden 2021–2025, up to Jan 3, 2025 | −20.0 |")
      expect(page).to have_text("The index ended higher in", count: 1).and have_text("in 2 of the 2 completed presidencies.")
      expect(page).to have_text("Best change per year", count: 1)
      expect(small_chart[:readings].flatten.last).to start_with("Joe Biden, 2021–2025, up to Jan 3, 2025 · −")
    end

    it "draws no chart for an index with a single president to show", :aggregate_failures do
      Assets::Value.joins(:asset).where(assets: { symbol: "^FCHI" }, date: ...Date.new(2017, 5, 12)).delete_all
      visit "/stocks-by-president"

      expect(tables.last.size).to eq(1)
      expect(page).to have_css(".small-chart", count: 1)
    end

    it "explains itself before the first prices arrive" do
      Asset.destroy_all
      visit "/stocks-by-president"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows the whole tables, in both languages", :aggregate_failures do
      emulate_width(320)

      ["/stocks-by-president", "/fr/stocks-by-president"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 2)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
