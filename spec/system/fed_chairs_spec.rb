# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks by Fed chair" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    seed("^GSPC", "2006-01-31" => 80, "2014-01-31" => 100, "2014-06-02" => 130, "2018-02-02" => 150, "2018-12-24" => 120, "2026-05-21" => 300, "2026-12-01" => 330)
    seed("^FCHI", "2003-10-31" => 100, "2011-10-31" => 90, "2019-10-31" => 180, "2026-12-01" => 270)
  end

  # Flat between two of the given closes, with a session a week, up to the last of them.
  def seed(symbol, closes)
    closes = closes.transform_keys { |day| Date.parse(day) }
    dates = [*closes.keys.first.step(closes.keys.last, 7), *closes.keys].uniq.sort
    close = nil
    seed_asset_values(create(:index, symbol: symbol), dates) { |date, _i| { close: close = closes.fetch(date, close) } }
  end

  def tables = all("table").map { |table| table.all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      travel_to(Date.new(2026, 12, 2))
    end

    it "opens from the list of statistics and measures the S&P 500 under each chair of the Fed", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Stocks by Fed chair" }

      expect(page).to have_current_path("/stocks-by-fed-chair")
      expect(all("h2 a").map(&:text)).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("Kevin Warsh, in office since May 22, 2026: +10.0%, at the close of Dec 1, 2026.")
      expect(page).to have_text("After 193 days in office, the index had done better in 1 of the 3 earlier terms that lasted as long.")
      expect(page).to have_text("The index ended higher in 3 of the 3 completed terms.")
      expect(page).to have_text("Best change per year of a completed term: Janet Yellen (+10.7%). Worst: Ben Bernanke (+2.8%).")
      expect(page).to have_text("The table starts on February 1, 1936", count: 1).and have_text("The European Central Bank was founded", count: 1)
      expect(page).to have_css("h3", text: "S&P 500 by Fed chair, in %").and have_css("h3", text: "CAC 40 by ECB president, in %")
      expect(tables.first).to eq(["Kevin Warsh since 2026, up to Dec 1, 2026 | +10.0 | — | 0.0 | +10.0",
                                  "Jerome Powell 2018–2026 | +100.0 | +8.7 | −20.0 | 0.0",
                                  "Janet Yellen 2014–2018 | +50.0 | +10.7 | 0.0 | +30.0", "Ben Bernanke 2006–2014 | +25.0 | +2.8 | 0.0 | 0.0"])
    end

    it "draws the change per year under each of them, but for a chair in their first year", :aggregate_failures do
      visit "/stocks-by-fed-chair"

      expect([small_chart[:label], small_chart(1)[:label]]).to match([a_string_including("under each Fed chair"), a_string_including("under each ECB president")])
      expect(small_chart[:readings].flatten).to eq(["Ben Bernanke, 2006–2014 · +2.8%", "Janet Yellen, 2014–2018 · +10.7%", "Jerome Powell, 2018–2026 · +8.7%"])
    end

    it "puts the CAC 40 under each president of the ECB first in French, from the page by president", :aggregate_failures do
      visit "/fr/stocks-by-president"
      within("main") { click_link "La Bourse par président de la BCE et de la Fed" }

      expect(page).to have_current_path("/fr/stocks-by-fed-chair")
      expect(all("h2 a").map(&:text)).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("Christine Lagarde, en fonction depuis le 1er novembre 2019 : +50,0 %, à la clôture du 1er décembre 2026.", normalize_ws: true)
      expect(tables.first).to match([a_string_starting_with("Christine Lagarde depuis 2019, jusqu'au 1er déc. 2026 | +50,0 |"),
                                     a_string_starting_with("Mario Draghi 2011–2019 | +100,0 |"),
                                     a_string_starting_with("Jean-Claude Trichet 2003–2011 | −10,0 |")])
    end

    it "calls nobody in office once the last known term has ended" do
      travel_to(Date.new(2027, 2, 8))
      visit "/stocks-by-fed-chair"

      expect(page).to have_text("Kevin Warsh, in office since").and have_no_text("Christine Lagarde, in office since")
    end

    it "explains itself before the first prices arrive" do
      Asset.destroy_all
      visit "/stocks-by-fed-chair"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows the whole tables, in both languages", :aggregate_failures do
      emulate_width(320)

      ["/stocks-by-fed-chair", "/fr/stocks-by-fed-chair"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 2)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
