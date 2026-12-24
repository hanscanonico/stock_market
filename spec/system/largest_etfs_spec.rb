# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Largest ETFs" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.zone.local(2026, 12, 20, 12))
    asset_with(:etf, "VOO", "Vanguard S&P 500 ETF", 2016 => 40, 2021 => 80, 2025 => 100)
    asset_with(:etf, "SMH", "VanEck Semiconductor ETF", 2016 => 12, 2021 => 60, 2025 => 80)
    asset_with(:etf, "TLT", "iShares 20+ Year Treasury Bond ETF", 2016 => 160, 2021 => 160, 2025 => 130)
    asset_with(:etf, "IBIT", "iShares Bitcoin Trust ETF", 2025 => 160)
    asset_with(:index, "^SP500TR", "S&P 500 with dividends reinvested", 2016 => 39.9, 2021 => 79, 2025 => 100.04)
  end

  def asset_with(type, symbol, name, closes)
    asset = create(type, symbol: symbol, name: name, currency: "USD")
    dates = closes.keys.map { |year| Date.new(year, 12, 16) } + [Date.new(2025, 12, 31), Date.new(2026, 12, 18)]
    seed_asset_values(asset, dates) { |_date, i| { close: [*closes.values, closes[2025], 120][i] } }
    asset.update!(current_price: 120, current_price_date: dates.last)
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer, ranked since the start of the year, without the index", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Largest ETFs" }

      expect(page).to have_css("h1", text: "The 100 largest US ETFs in 2026, and over 1, 5 and 10 years")
      expect(table_rows).to eq(["VanEck Semiconductor ETF (SMH) $120.00 +50.0% +50.0% +100% +900%",
                                "Vanguard S&P 500 ETF (VOO) $120.00 +20.0% +20.0% +50% +200%",
                                "iShares 20+ Year Treasury Bond ETF (TLT) $120.00 −7.7% −7.7% −25% −25%",
                                "iShares Bitcoin Trust ETF (IBIT) $120.00 −25.0% −25.0% — —"])
      expect(page).to have_text("96 funds are missing from the table, for lack of recent prices.")
    end

    it "doesn't count a fund that shows the index's own return as ahead of it" do
      visit largest_etfs_path

      expect(page).to have_text("Since the start of 2026, 1 of 4 funds has beaten the S&P 500, whose return is +20.0%. " \
                                "Median return of the funds: +6.2%.")
    end

    it "ranks over another period, with the funds too young for it last", :aggregate_failures do
      visit largest_etfs_path
      click_link "10 years"

      expect(page).to have_current_path(largest_etfs_path(period: "ten_years"))
      expect(table_rows.map { |row| row[/\((\w+)\)/, 1] }).to eq(%w[SMH VOO TLT IBIT])
      expect(page).to have_link("2026", href: "/largest-etfs")
      expect(page).to have_css("link[rel=canonical][href$='/largest-etfs']", visible: :all)
      expect(page).to have_css("th[aria-sort=descending]", text: "10 years", count: 1).and have_css("th[aria-sort]", count: 1)
      expect(page).to have_text("Over the past ten years, 1 of 3 funds has beaten the S&P 500, whose return is +201%. " \
                                "Median return of the funds: +200%.")
    end

    it "reads in French, and its links stay in French", :aggregate_failures do
      visit "/fr/largest-etfs"

      expect(page).to have_text(/1 fonds sur 4 a battu le S&P 500, dont la performance est de \+20,0.%/)
      expect(page).to have_link("5 ans", href: "/fr/largest-etfs?period=five_years")
      expect(page).to have_link("VanEck Semiconductor ETF (SMH)", href: "/fr/instruments/SMH")
      expect(page).to have_link(href: "/fr/articles/qu-est-ce-qu-un-etf")
    end

    it "gives the count, the period and the note for Europeans in French", :aggregate_failures do
      Asset.find_by!(symbol: "TLT").asset_values.order(:date).last.update!(close: 500)
      visit "/fr/largest-etfs?period=ten_years"

      expect(page).to have_text("En dix ans, 2 fonds sur 3 ont battu le S&P 500")
      expect(page).to have_text("Les particuliers européens ne peuvent en général pas acheter ces fonds américains")
    end

    it "says in words that no fund is ahead, in French" do
      Asset.find_by!(symbol: "^SP500TR").asset_values.order(:date).last.update!(close: 500)
      visit "/fr/largest-etfs"

      expect(page).to have_text("Depuis le début de 2026, aucun des 4 fonds n'a battu le S&P 500, dont la performance est de")
    end

    it "keeps its table if the index has no price", :aggregate_failures do
      Asset.find_by!(symbol: "^SP500TR").update!(current_price_date: nil)
      visit largest_etfs_path

      expect(table_rows.size).to eq(4)
      expect(page).to have_no_text("beaten the S&P 500")
    end

    it "is linked from the guide to ETFs, in both languages", :aggregate_failures do
      visit article_path("what-is-an-etf")
      expect(page).to have_link("the returns of the 100 largest US ETFs over one, five and ten years", href: "/largest-etfs")

      visit "/fr/articles/qu-est-ce-qu-un-etf"
      expect(page).to have_link("les performances des 100 plus grands ETF américains sur un, cinq et dix ans", href: "/fr/largest-etfs")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows every figure without scrolling sideways", :aggregate_failures do
      emulate_width(320)
      visit "/fr/largest-etfs"

      expect(page).to have_css("tbody .asset-table-price", text: /120,00.\$/, count: 4)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.group-returns'))")).to eq(0)
    end
  end
end
