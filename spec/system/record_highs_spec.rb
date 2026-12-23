# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Record highs" do
  before do
    seed_index("^GSPC", 100.0, 110.0, 90.0, 99.0)
    seed_index("^FCHI", 200.0, 210.0, 190.0, 220.0)
  end

  def seed_index(symbol, base, record, *later)
    closes = ([base] * 12) + [record] + ([later.first] * 11) + later
    seed_asset_values(create(:index, symbol: symbol), closes.each_index.map { |i| Date.new(2001, 1, 31) >> i }) do |_date, i|
      { open: closes[i], close: closes[i] }
    end
  end

  def names = all("h2 a").map(&:text)
  def rows = all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer and shows the latest record, what followed and the records of each year", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Record highs" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("Highest close: 110.00, on Jan 31, 2002. Its latest close, 99.00 on Feb 28, 2003, is 10.0% below.")
      expect(page).to have_text("It has not closed at a record in 2003. Total since 2002: 1, or 7% of all sessions.")
      expect(page).to have_no_text("One year after a record")
      expect(rows.first(4)).to eq(["6 months | 0% | 13% | −18.2% | −1.0%", "1 year | 0% | 50% | −18.2% | −4.1%", "3 years | — | — | — | —", "5 years | — | — | — | —"])
      expect(rows.last(10).first(2)).to eq(["2003 | 0 | 1", "2002 | 1 | 1"])
    end

    it "puts the CAC 40 first in French, at a record on its last day", :aggregate_failures do
      visit "/fr/record-highs"

      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("Plus haut historique en clôture : 220,00 points, le 28 février 2003. C'est aussi sa dernière clôture.")
      expect(page).to have_text("Sa plus longue attente entre deux records a duré du 31 janvier 2002 au 28 février 2003.")
    end

    it "never puts the last close 0.0% below the record" do
      seed_asset_values(Asset.find_by(symbol: "^GSPC"), [Date.new(2003, 3, 31)]) { { open: 109.99, close: 109.99 } }
      visit "/record-highs"

      expect(page).to have_text("Highest close: 110.00, on Jan 31, 2002. Its latest close, 109.99 on Mar 31, 2003, is 0.01% below.")
    end

    it "opens from the guide on market timing" do
      visit "/fr/articles/rater-les-meilleurs-jours-en-bourse"
      click_link "ce qu'ont fait le CAC 40 et le S&P 500 après chaque record de clôture"

      expect(page).to have_current_path("/fr/record-highs")
    end
  end

  it "shows no count for a year that an index's prices never reached" do
    driven_by(:rack_test)
    weeks = (Date.new(2003, 3, 7)..Date.new(2004, 1, 2)).step(7).to_a
    seed_asset_values(Asset.find_by(symbol: "^GSPC"), weeks) { { open: 99.0, close: 99.0 } }
    visit "/record-highs"

    expect(rows.last(10).first(2)).to eq(["2004 | 0 | —", "2003 | 0 | 1"])
  end

  it "explains itself before the first prices arrive" do
    driven_by(:rack_test)
    Asset.destroy_all
    visit "/record-highs"

    expect(page).to have_text("No closing prices yet.")
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "fits the page and scrolls the wide tables inside their frame", :aggregate_failures do
      emulate_width(320)
      visit "/fr/record-highs"

      expect(page).to have_css(".period-table-container", count: 3)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth > e.clientWidth)(document.querySelector('.period-table-container'))")).to be(true)
    end
  end
end
