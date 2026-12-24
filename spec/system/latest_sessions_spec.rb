# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Latest sessions" do
  # A flat year, a record at 110, a slide, then a rise back to 104.5; the CAC 40 falls instead.
  before do
    seed_market(create(:index, symbol: "^GSPC"), [110, 99, 98, 97, 96, 95, 104.5])
    seed_market(create(:index, symbol: "^FCHI"), [90, 95, 96, 97, 98, 99, 90])
    seed_market(create(:crypto, symbol: "BTC-USD"), [101, 102, 120])
  end

  def seed_market(asset, closes)
    dates = (Date.new(2022, 12, 1)..Date.new(2024, 1, 20)).select(&:on_weekday?)
    flat = dates.index(Date.new(2024, 1, 1))
    seed_asset_values(asset, dates.first(flat + closes.size)) { |_date, i| { close: i < flat ? 100 : closes[i - flat] } }
  end

  def names = all("h2 a").map(&:text)
  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and gives the last day that was as large", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Latest sessions in context" }

      expect(names).to eq(["S&P 500", "Bitcoin", "CAC 40"])
      expect(page).to have_text("On Jan 9, 2024, it closed at 105 points, up 10.00%. " \
                                "It was then 5.0% below its record close of Jan 1, 2024.")
      expect(page).to have_text("On Jan 9, 2024, it closed at 90 points, down 9.09%. It was then")
      expect(rows(0).first(2)).to eq(["Jan 9, 2024 | +10.00% 105 points | Largest rise since Jan 1, 2024 Highest close since Jan 1, 2024",
                                      "Jan 8, 2024 | −1.04% 95 points | Lowest close since at least 2022"])
      expect(rows(2).first).to eq("Jan 9, 2024 | −9.09% 90 points | Largest fall since Jan 1, 2024 Lowest close since Jan 1, 2024")
    end

    it "names a record, and shows a dash for a day like the ones before", :aggregate_failures do
      visit "/latest-sessions"

      expect(page).to have_text("On Jan 3, 2024, it closed at $120, up 17.65%. That made 3 rises in a row. That was a record close.")
      expect(rows(1).first).to eq("Jan 3, 2024 | +17.65% $120 | Largest rise since at least 2022 Record close")
      expect(rows(1).last).to end_with("| 0.00% $100 | —")
    end

    it "says that a close equals the record instead of setting it" do
      seed_market(create(:index, symbol: "^NDX"), [110, 105, 110])
      visit "/latest-sessions"

      expect(page).to have_text("up 4.76%. That equaled its record close of Jan 1, 2024.")
    end

    it "calls a close that didn't move unchanged" do
      seed_market(create(:index, symbol: "^NDX"), [110, 110])
      visit "/latest-sessions"

      expect(page).to have_text("On Jan 2, 2024, it closed at 110 points, unchanged.")
    end

    it "never puts a close 0.0% below the record" do
      seed_market(create(:index, symbol: "^NDX"), [6978.6, 6976.44])
      visit "/latest-sessions"

      expect(page).to have_text("down 0.03%. It was then 0.03% below its record close of Jan 1, 2024.")
    end

    it "never calls a rise or a fall 0.00%", :aggregate_failures do
      seed_market(create(:index, symbol: "^NDX"), [6978.6, 6978.3])
      visit "/latest-sessions"

      expect(page).to have_text("down 0.004%. It was then 0.004% below its record close of Jan 1, 2024.")
      expect(rows(1).first).to start_with("Jan 2, 2024 | −0.004% 6,978 points")
    end

    it "colors the changes, keeps each date on one line and explains the table", :aggregate_failures do
      visit "/latest-sessions"

      expect(page).to have_css("td .article-up", text: "+10.00%").and have_css("td .article-down", text: "−9.09%")
      expect(page.html).to include("Largest rise since Jan\u00a01,\u00a02024")
      expect(page).to have_text("“Largest rise since” gives").and have_text("A dash means").and have_text("Bitcoin trades every day")
    end

    it "puts the CAC 40 first in French", :aggregate_failures do
      visit "/fr/latest-sessions"

      expect(names).to eq(["CAC 40", "S&P 500", "Bitcoin"])
      expect(page).to have_text("Le 9 janvier 2024, il a clôturé à 90 points, en baisse de 9,09 %.", normalize_ws: true)
      expect(rows(0).first).to end_with("Plus forte baisse depuis le 1er janv. 2024 Plus basse clôture depuis le 1er janv. 2024")
    end

    it "says so before the first prices" do
      Assets::Value.delete_all
      Rails.cache.clear
      visit "/latest-sessions"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows the whole tables, in both languages", :aggregate_failures do
      emulate_width(320)

      ["/latest-sessions", "/fr/latest-sessions"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 3)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
