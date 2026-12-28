# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Returns by month" do
  # Flat, but for a gain each April and a loss each September; the turn of 2021 gains 2% on the S&P 500 only.
  before do
    seed_index("^GSPC", april: 1.1, september: 0.95, turn: 1.02)
    seed_index("^FCHI", april: 1.05, september: 0.9, turn: 1.0)
  end

  def seed_index(symbol, april:, september:, turn:)
    close = 100.0
    bars = (Date.new(2020, 1, 1)..Date.new(2021, 2, 5)).reject { |date| date.saturday? || date.sunday? }.to_h do |date|
      close *= { Date.new(2020, 4, 1) => april, Date.new(2020, 9, 1) => september, Date.new(2021, 1, 4) => turn }.fetch(date, 1)
      [date, close]
    end
    seed_asset_values(create(:index, symbol: symbol), bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
  end

  def names = all("h2 a").map(&:text)
  def rows = all("tbody tr, tfoot tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer and shows each month, both halves of the year and the year-end rally", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Returns by month" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("Highest average: April (+10.0%). Lowest: September (−5.0%).")
      expect(page).to have_text("February 2021: 0.0%, at the close of Feb 5, 2021.", count: 2)
      expect(page).to have_text("Finished months from February 2020 to January 2021.")
      expect(rows.values_at(0, 3, 8, 12, 13)).to eq(["January | 100% | 100% | +2.0% | +2.0%", "April | 100% | 100% | +10.0% | +10.0%",
                                                     "September | 0% | 0% | −5.0% | −5.0%", "November to April | — | — | — | —",
                                                     "May to October | 0% | 0% | −5.0% | −5.0%"])
      expect(rows.last(3)).to eq(["2020–2021 | +2.0% | 0.0%", "Winters up | 100% | 0%", "Average change | +2.0% | 0.0%"])
    end

    # Each January loses 11% in 2001, then gains 10%.
    it "sets the last 20 years beside all of them" do
      Asset.destroy_all
      closes = (2001..2021).reduce([100.0]) { |all, year| all + ([all.last * (year == 2001 ? 0.89 : 1.1)] * 12) }
      month_ends = closes.each_index.map { |i| (Date.new(2000, 12, 1) >> i).end_of_month }
      seed_asset_values(create(:index, symbol: "^GSPC"), month_ends) { |_date, i| { open: closes[i], close: closes[i] } }
      visit "/returns-by-month"

      expect(small_chart[:readings].first).to eq("January · all years +9.0% · last 20 years +10.0%")
    end

    it "puts the CAC 40 first in French, and opens from its guide", :aggregate_failures do
      visit "/fr/articles/performance-cac-40-historique"
      click_link "le CAC 40 et le S&P 500 mois par mois"

      expect(page).to have_current_path("/fr/returns-by-month")
      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("Moyenne la plus haute : avril (+5,0 %). La plus basse : septembre (−10,0 %).")
      expect(page).to have_text("Mois terminés depuis février 2020, jusqu'en janvier 2021.")
    end
  end

  it "draws the months of each index, and reads one under the pointer or with the arrow keys", :aggregate_failures, :js do
    accept_cookie_consent
    visit "/returns-by-month"

    labels = ["S&P 500", "CAC 40"].map { |name| "#{name}: average change of each month, over all years and over the last 20" }
    expect(all(".column-chart svg").pluck("aria-label")).to eq(labels)
    expect(all(".chart-reader-slider", visible: :all).pluck("aria-label")).to eq(labels)
    within(first(".column-chart")) do
      expect(all("rect").pluck(:class).tally).to eq("is-positive" => 2, "is-negative" => 1)
      find("rect.is-negative").hover
      expect(page).to have_css(".chart-reading", text: "September · all years −5.0% · last 20 years −5.0%")
      find(".chart-reader-slider", visible: :all).send_keys(*([:right] * 2))
      expect(page).to have_css(".chart-reading", text: "November · all years 0.0% · last 20 years 0.0%")
    end
  end

  it "explains itself before the first prices arrive" do
    driven_by(:rack_test)
    Asset.destroy_all
    visit "/returns-by-month"

    expect(page).to have_text("No closing prices yet.")
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    def height_of_chart = page.evaluate_script("document.querySelector('.column-chart').offsetHeight")

    it "fits the page and scrolls the wide tables inside their frame", :aggregate_failures do
      emulate_width(320)
      visit "/fr/returns-by-month"

      expect(page).to have_css(".period-table-container", count: 3)
      room = height_of_chart
      first(".column-chart .chart-reader-slider", visible: :all).send_keys(:left)
      expect(page).to have_css(".chart-reading", text: "Novembre · toutes les années 0,0 % · 20 dernières 0,0 %")
      expect(height_of_chart).to eq(room)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth > e.clientWidth)(document.querySelector('.period-table-container'))")).to be(true)
    end
  end
end
