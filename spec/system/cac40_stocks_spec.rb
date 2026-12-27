# frozen_string_literal: true

require "rails_helper"

RSpec.describe "CAC 40 stocks" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.zone.local(2026, 12, 20, 12))
    stock_with("OR.PA", "L'Oréal S.A.", 2016 => 40, 2021 => 80, 2025 => 100)
    stock_with("RNO.PA", "Renault S.A.", 2016 => 200, 2021 => 50, 2025 => 160)
    stock_with("STLAP.PA", "Stellantis N.V.", 2025 => 125)
  end

  def stock_with(symbol, name, closes)
    stock = create(:stock, symbol: symbol, name: name, currency: "EUR")
    closes.each { |year, close| create(:stock_value, asset: stock, date: Date.new(year, 12, 16), close: close) }
    create(:stock_value, asset: stock, date: Date.new(2025, 12, 31), close: closes.fetch(2025))
    create(:stock_value, asset: stock, date: Date.new(2026, 12, 18), close: 120)
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer, ranked since the start of the year", :aggregate_failures do
      visit root_path
      within("footer") { click_link "CAC 40 stocks" }

      expect(page).to have_css("h1", text: "CAC 40 stocks in 2026, and over 1, 5 and 10 years")
      expect(page).to have_text("The order is that of the close of Dec 18, 2026.").and have_text("1 of 3 stocks has risen. Median return: −4.0%.")
      expect(page).to have_text("37 stocks are missing from the table, for lack of recent prices.")
      expect(table_rows).to eq(["L'Oréal S.A. OR.PA €120.00 +20.00% +20.0% +20.0% +50% +200%",
                                "Stellantis N.V. STLAP.PA €120.00 −4.00% −4.0% −4.0% — —",
                                "Renault S.A. RNO.PA €120.00 −25.00% −25.0% −25.0% +140% −40%"])
    end

    it "still names the finished year before the first session of the next", :aggregate_failures do
      travel_to(Time.zone.local(2027, 1, 2, 12))
      visit cac40_stocks_path

      expect(page).to have_css("h1", text: "CAC 40 stocks in 2026, and over 1, 5 and 10 years")
      expect(table_rows.first).to start_with("L'Oréal S.A. OR.PA €120.00 +20.0%")
    end

    it "ranks over another period, with the stocks it can't measure last", :aggregate_failures do
      visit cac40_stocks_path
      click_link "5 years"

      expect(page).to have_css("th[aria-sort=descending]", text: "5 years", count: 1).and have_css("th[aria-sort]", count: 1)
      expect(page).to have_text("In five years, 2 of 2 stocks have risen. Median return: +95%.")
      expect(table_rows.map { |row| row[/^\S+/] }).to eq(%w[Renault L'Oréal Stellantis])
    end

    it "reads in French and leads to a stock and to the guide", :aggregate_failures do
      visit "/fr/cac-40-stocks"

      expect(page).to have_css("tbody tr", text: /L'Oréal S\.A\.\s+OR\.PA\s+120,00.€\s+\+20,00.%\s+\+20,0.%/)
      expect(page).to have_link("L'histoire du CAC 40\u00a0: rendements, krachs et poids des dividendes", href: "/fr/articles/performance-cac-40-historique")
      expect(page).to have_link("Renault S.A.", href: "/fr/instruments/RNO.PA")
    end

    it "says in words that no stock has risen, in French" do
      Asset.find_by!(symbol: "OR.PA").asset_values.order(:date).last.update!(close: 90)
      visit "/fr/cac-40-stocks"

      expect(page).to have_text("Depuis le début de 2026, aucune des 3 actions n'a monté.")
    end

    it "ranks by the year for a period it doesn't know" do
      visit cac40_stocks_path(period: "forever")

      expect(page).to have_css("th[aria-sort=descending]", text: "2026")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows every figure without scrolling sideways", :aggregate_failures do
      emulate_width(320)
      visit "/fr/cac-40-stocks"

      expect(page).to have_css("tbody .asset-table-price", text: /120,00.€/, count: 3)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.group-returns'))")).to eq(0)
    end

    context "with the current prices" do
      include_context "with live quotes"

      it "keeps each price clear of the name, and says once the day that most of them closed on", :aggregate_failures do
        travel_to(evening = Time.utc(2026, 12, 21, 17))
        Asset.find_by!(symbol: "RNO.PA").update!(name: "Compagnie de Saint-Gobain S.A.")
        publish(live_quote("OR.PA", price: 108.34, previous_close: 120.0, zone: "Europe/Paris", opens_at: evening - 9.hours, closes_at: evening - 30.minutes, at: evening - 25.minutes))
        emulate_width(320)
        visit "/fr/cac-40-stocks"

        expect(page).to have_css("thead .asset-table-price", text: "Prix\nClôture 18 déc.")
        expect(all("tbody .asset-table-price-date").map(&:text)).to eq(["Clôture 21 déc."])
        expect(page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.group-returns'))")).to eq(0)
        gaps = page.evaluate_script(<<~JS)
          [...document.querySelectorAll(".group-returns tr")].map((row) =>
            row.querySelector(".asset-table-price").getBoundingClientRect().left - row.querySelector(".instrument-name").getBoundingClientRect().right)
        JS
        expect(gaps).to all(be >= 0)
      end
    end
  end
end
