# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks that have gone up every year" do
  # +rises+ full years up to 2025, after one that fell.
  def riser(symbol, rises, name: symbol, currency: "USD")
    create(:stock, symbol: symbol, name: name, currency: currency).tap do |stock|
      years = ((2023 - rises)..2025).to_a
      dates = [*years.map { |year| Date.new(year + 1).prev_weekday }, Date.new(2026, 12, 23)]
      seed_asset_values(stock, dates) { |_date, i| { close: [90, 100, 80][i] || (80 * (1.1**(i - 2))).round(4) } }
      stock.refresh_price_cache!
    end
  end

  def table_rows(section) = all("##{section} tbody tr").map { |row| row.text.squish }

  context "with prices" do
    before do
      driven_by(:rack_test)
      riser("CTAS", 9, name: "Cintas")
      riser("BRK-B", 7, name: "Berkshire Hathaway")
      riser("KO", 6, name: "Coca-Cola")
      riser("CS.PA", 5, name: "AXA", currency: "EUR")
      riser("OR.PA", 4, name: "L'Oréal", currency: "EUR")
    end

    it "lists the US runs of seven years or more, then those of the CAC 40 from five", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Stocks up every year" }

      expect(page).to have_current_path("/stocks-up-every-year").and have_css("h1", exact_text: "Stocks that have gone up every year")
      expect(all("section h2").map(&:text)).to eq(["US stocks", "CAC 40 stocks", "See also"])
      expect(find_by_id("us")).to have_text("We follow 3 with at least 7 full years of prices, and 2 rose in each of the last 7, up to 2025. The longest run is 9 years.")
        .and have_text("At the close of Dec 23, 2026.")
      expect(all("#us thead th").map(&:text)).to eq(["Name", "Price Close Dec 23", "Years", "Since", "Weakest", "2026"])
      expect(table_rows("us")).to match([/\ACTAS Cintas \$\d+\.\d\d 9 2017 \+10\.0% 20\d\d \+10\.0%\z/, /\ABRK-B Berkshire Hathaway \$\d+\.\d\d 7 2019 /])
      expect(table_rows("cac40")).to match([/\AAXA CS\.PA €\d+\.\d\d 5 2021 /])
    end

    it "says how rare long runs are and what followed them", :aggregate_failures do
      visit "/stocks-up-every-year"

      expect(all(".period-table tbody tr").map { |row| row.text.squish })
        .to eq(["the last 3 years 100.0% 3 of 3", "the last 5 years 100.0% 3 of 3", "the last 7 years 66.7% 2 of 3", "the last 10 years 0.0% 0 of 1"])
      expect(page).to have_text("Since 2006, US stocks that had risen 5 years in a row or more rose again the next year in 100% of cases.")
    end

    it "opens on the CAC 40 in French", :aggregate_failures do
      visit "/fr/stocks-up-every-year"

      expect(all("section h2").map(&:text)).to eq(["Actions du CAC 40", "Actions américaines", "Voir aussi"])
      expect(find_by_id("cac40")).to have_text("Nous en suivons 2 qui ont au moins 5 années complètes de cours. Une seule a monté chacune des 5 dernières, jusqu'à 2025.")
      expect(page).to have_link("Cintas", href: "/fr/instruments/CTAS")
      expect(page).to have_text(/ont encore monté l'année suivante dans 100.% des cas/)
    end
  end

  it "says so while there are no prices" do
    driven_by(:rack_test)
    visit "/stocks-up-every-year"

    expect(page).to have_text(I18n.t("movers.no_prices"))
  end

  context "on a phone", :js do
    after { clear_emulated_width }

    it "keeps every column on the screen, in both languages", :aggregate_failures do
      riser("CTAS", 9, name: "Cintas Corporation of a Rather Long Name")
      emulate_width(320)

      %w[/stocks-up-every-year /fr/stocks-up-every-year].each do |path|
        visit path
        expect(page).to have_css("#us tbody tr")
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("(() => { const box = document.querySelector('.assets-table-container'); return box.scrollWidth - box.clientWidth })()")).to be <= 0
      end
    end
  end
end
