# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Returns by quarter" do
  # The change of the S&P 500 in each quarter from 2023 on; the CAC 40 does the opposite.
  let(:changes) { [10, -5, 0, 20, -10, 5, 2, 8, 4] }

  before do
    seed_index("^GSPC", changes)
    seed_index("^FCHI", changes.map(&:-@))
  end

  # Flat within a quarter, and stopped on the 15th day of the last one.
  def seed_index(symbol, changes, from: 2023)
    levels = changes.reduce([100.0]) { |all, change| [*all, all.last * (1 + (change / 100.0))] }
    last_quarter = Date.new(from, 1, 1) >> (3 * (changes.size - 1))
    dates = (Date.new(from - 1, 12, 1)..(last_quarter + 14)).select(&:on_weekday?)
    seed_asset_values(create(:index, symbol: symbol), dates) do |date, _i|
      { close: levels[((date.year - from) * 4) + date.quarter] }
    end
  end

  def names = all("h2 a").map(&:text)
  def tables = all("table").map { |table| table.all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and gives every quarter and what each one usually does", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Returns by quarter" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("Q1 2025: +4.0%, at the close of Jan 15, 2025.")
      expect(page).to have_text("Since 2023, the index has risen in 63% of complete quarters. " \
                                "The fourth quarter has the highest average (+14.0%), and the first the lowest (0.0%).")
      expect(page).to have_text("Best quarter: Q4 2023 (+20.0%). Worst: Q1 2024 (−10.0%).")
      expect(tables.first).to eq(["Q1 | 50% | 0.0% 0.0% | +10.0% 2023 | −10.0% 2024", "Q2 | 50% | 0.0% 0.0% | +5.0% 2024 | −5.0% 2023",
                                  "Q3 | 50% | +1.0% +1.0% | +2.0% 2024 | 0.0% 2023", "Q4 | 100% | +14.0% +14.0% | +20.0% 2023 | +8.0% 2024"])
      expect(tables.second).to eq(["2025 | +4.0* | — | — | — | +4.0*", "2024 | −10.0 | +5.0 | +2.0 | +8.0 | +4.1",
                                   "2023 | +10.0 | −5.0 | 0.0 | +20.0 | +25.4"])
      expect(page).to have_text("* Up to the close of Jan 15, 2025.", count: 2)
      expect(page.text.index("90 stocks")).to be < page.text.index("CAC 40 closes start")
    end

    it "sets the last 20 years beside all of them, in the chart and in the table", :aggregate_failures do
      Asset.destroy_all
      seed_index("^GSPC", [21, -42, 0, 63, *([1, 2, 3, -4] * 20), 1], from: 2005)
      visit "/returns-by-quarter"

      expect(tables.first.map { |row| row.split(" | ").values_at(0, 2) }).to eq([["Q1", "+2.0% +1.0%"], ["Q2", "−0.1% +2.0%"],
                                                                                 ["Q3", "+2.9% +3.0%"], ["Q4", "−0.8% −4.0%"]])
      expect(small_chart).to eq(
        label: "S&P 500: average change of each quarter, over all years and over the last 20",
        legend: ["since 2005", "last 20 years"], scale: %w[−4% −2% 0% +2%], names: %w[Q1 Q2 Q3 Q4],
        readings: ["Q1 · since 2005 +2.0% · last 20 years +1.0%", "Q2 · since 2005 −0.1% · last 20 years +2.0%",
                   "Q3 · since 2005 +2.9% · last 20 years +3.0%", "Q4 · since 2005 −0.8% · last 20 years −4.0%"]
      )
    end

    it "puts the CAC 40 first in French, and opens from its guide", :aggregate_failures do
      visit "/fr/articles/performance-cac-40-historique"
      click_link "le CAC 40 trimestre par trimestre"

      expect(page).to have_current_path("/fr/returns-by-quarter")
      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("T1 2025 : −4,0 %, à la clôture du 15 janvier 2025.", normalize_ws: true)
      expect(tables.second.first).to eq("2025 | −4,0* | — | — | — | −4,0*")
    end

    it "never compares a single complete quarter with itself, and says nothing of an index without prices", :aggregate_failures do
      Asset.find_by(symbol: "^FCHI").destroy
      Asset.find_by(symbol: "^GSPC").asset_values.where(date: ...Date.new(2024, 9, 2)).delete_all
      visit "/returns-by-quarter"

      expect(all("li", text: "quarter").map(&:text)).to include("Since 2024, the index has risen in 100% of complete quarters.")
      expect(tables.first).to eq(["Q4 | 100% | +8.0% +8.0% | +8.0% 2024 | +8.0% 2024"])
      expect(page).to have_no_text("Best quarter").and have_no_text("highest average").and have_no_text("Our CAC 40 closes")
    end

    it "explains itself before the first prices arrive" do
      Asset.destroy_all
      visit "/returns-by-quarter"

      expect(page).to have_text("We don't have enough closing prices to measure a quarter yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows the whole tables, in both languages", :aggregate_failures do
      emulate_width(320)

      ["/returns-by-quarter", "/fr/returns-by-quarter"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 4)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
