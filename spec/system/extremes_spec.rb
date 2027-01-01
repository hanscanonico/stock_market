# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Best and worst periods of an index" do
  def seed(symbol, closes)
    closes = closes.transform_keys { |date| Date.iso8601(date) }
    seed_asset_values(create(:index, symbol: symbol), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      seed("^FCHI", "2026-10-30" => 100, "2026-11-30" => 80, "2026-12-01" => 88, "2026-12-07" => 88)
      seed("^GSPC", "1957-03-01" => 10, "1957-03-04" => 100, "1957-03-05" => 95)
    end

    it "opens from the footer on the CAC 40 in French, with a dash where there is nothing to rank", :aggregate_failures do
      visit "/fr"
      within("footer") { click_link "Pires et meilleures séances" }

      expect(page).to have_current_path("/fr/best-and-worst-days")
      expect(first("h2").text).to eq("CAC 40")
      expect(rows("CAC 40\u00a0: pires et meilleures séances")).to eq(["1 | −20,0 % 30 nov. 2026 | +10,0 % 1er déc. 2026"])
      expect(rows("CAC 40\u00a0: pires et meilleurs mois")).to eq(["1 | −20,0 % novembre 2026 | —"])
      expect(page).to have_text("sa plus forte baisse en un jour est celle du 30 novembre 2026 (−20,0 %)")
    end

    it "opens on the S&P 500 in English, from the day it held 500 stocks", :aggregate_failures do
      visit "/best-and-worst-days"

      expect(first("h2").text).to eq("S&P 500")
      expect(page).to have_text("From Mar 4, 1957 to Mar 5, 1957.")
      expect(rows("S&P 500: worst and best days")).to eq(["1 | −5.0% Mar 5, 1957 | —"])
    end
  end

  context "with closes in two years" do
    before do
      driven_by(:rack_test)
      seed("^GSPC", "2024-12-30" => 100, "2024-12-31" => 90, "2025-01-02" => 99, "2025-01-03" => 103.95)
    end

    it "draws the worst and the best day of each, and nothing where a year has no fall", :aggregate_failures do
      visit "/best-and-worst-days"

      chart = find("figure", text: "Worst and best day of each year")
      columns = %w[above below].map { |side| chart.find("path.column-chart-#{side}", visible: :all)[:d].count("z") }
      expect(columns).to eq([1, 1])
      expect(chart).to have_text("2025 · no fall · best +10.0% (Jan 2)")
      expect(chart["data-chart-reading-points-value"]).to include("2024 · worst −10.0% (Dec\u00a031) · no rise")
    end
  end

  context "before the first prices arrive" do
    before { driven_by(:rack_test) }

    it "explains itself" do
      visit "/best-and-worst-days"

      expect(page).to have_css("h1", text: "The worst and best days").and have_no_css("table")
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      seed("^FCHI", "2008-09-30" => 100, "2008-10-10" => 78, "2008-10-13" => 87, "2008-10-20" => 90)
      emulate_width(320)
      visit "/fr/best-and-worst-days"

      expect(page).to have_css(".period-table-container", count: 4)
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
