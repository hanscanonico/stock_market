# frozen_string_literal: true

require "rails_helper"

RSpec.describe "CAC 40 around elections" do
  # Flat but for +10% on the day after the first round of 2022 and -20% on the day after the second.
  def seed_cac40(until_date)
    days = (Date.new(2021, 9, 1)..until_date).reject { |date| date.saturday? || date.sunday? }
    seed_asset_values(create(:index, symbol: "^FCHI"), days) do |date, _i|
      close = if date < Date.new(2022, 4, 11) then 100
              elsif date < Date.new(2022, 4, 25) then 110
              else 88
              end
      { open: close, close: close }
    end
  end

  def rows = all("tbody tr, tfoot tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and shows each election, then how often the index rose", :aggregate_failures do
      seed_cac40(Date.new(2022, 11, 1))
      visit "/fr/market-statistics"
      within("main") { click_link "Élection présidentielle" }

      expect(page).to have_current_path("/fr/cac-40-elections")
      expect(rows.values_at(0, 1, 2, 3)).to eq(["2022 | 0,0 % | +10,0 % | +10,0 % | −20,0 %", "En hausse | 0 sur 1 | 1 sur 1 | 1 sur 1 | 0 sur 1",
                                                "2022 | −20,0 % | −20,0 % | —", "En hausse | 0 sur 1 | 0 sur 1 | 0 sur 0"])
      expect(rows.last).to start_with("Après un jour quelconque | ")
      expect(page).to have_no_text("La prochaine élection")
    end

    it "says in English where the index stands before the next election" do
      seed_cac40(Date.new(2026, 12, 21))
      visit "/cac-40-elections"

      expect(page).to have_text("The next election is scheduled for Apr 18 and May 2, 2027.")
      expect(page).to have_text("Since Oct 16, 2026, six months before the first round, the CAC 40 is at 0.0%, " \
                                "at the close of Dec 21, 2026.")
    end

    it "explains itself before the first prices arrive" do
      visit "/cac-40-elections"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "fits the page and scrolls the wide tables inside their frame", :aggregate_failures do
      seed_cac40(Date.new(2022, 11, 1))
      emulate_width(320)
      visit "/fr/cac-40-elections"

      expect(page).to have_css(".period-table-container", count: 2)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth > e.clientWidth)(document.querySelector('.period-table-container'))")).to be(true)
    end
  end
end
