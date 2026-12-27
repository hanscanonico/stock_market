# frozen_string_literal: true

require "rails_helper"

RSpec.describe "US ETFs by type" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.zone.local(2026, 12, 22, 12))
    seed(:index, "^SP500TR", "S&P 500 with dividends", 2016 => 40, 2021 => 80, 2025 => 100)
    seed(:etf, "SCHD", "Schwab US Dividend Equity ETF", 2016 => 60, 2021 => 100, 2025 => 96)
    seed(:etf, "VYM", "Vanguard High Dividend Yield ETF", 2016 => 40, 2021 => 60, 2025 => 100)
    seed(:etf, "JEPI", "JPMorgan Equity Premium Income ETF", 2021 => 80, 2025 => 110)
  end

  # A close at the end of each year, then 120 at the newest session.
  def seed(type, symbol, name, closes)
    asset = create(type, symbol: symbol, name: name, currency: "USD")
    dates = closes.keys.map { |year| Date.new(year, 12, year < 2023 ? 20 : 31) } << Date.new(2026, 12, 21)
    seed_asset_values(asset, dates) { |_date, i| { close: [*closes.values, 120][i] } }
    asset.update!(current_price: 120, current_price_date: dates.last)
  end

  def rows = all(".group-returns tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics, and ranks the funds of a type beside the index", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "US ETFs by type" }
      expect(page).to have_css("h1", exact_text: "US ETFs by type").and have_text("SCHD, VIG, VYM and 5 more")
      expect(page).to have_css("link[rel=canonical][href$='/etfs']", visible: :all)

      click_link "Dividend ETFs"
      expect(page).to have_css("h1", exact_text: "Dividend ETFs today").and have_text("Funds that pick companies for the dividends they pay or raise.")
      expect(page).to have_text("Since the start of 2026, 1 of these 3 funds has beaten the S&P 500, which has returned +20.0%. Their median return is +20.0%.")
      expect(rows).to eq(["SCHD Schwab US Dividend Equity ETF $120.00 +25.00% +25.0% — +20% +100%",
                          "VYM Vanguard High Dividend Yield ETF $120.00 +20.00% +20.0% — +100% +200%",
                          "JEPI JPMorgan Equity Premium Income ETF $120.00 +9.09% +9.1% — +50% —"])
      expect(page).to have_text("the list isn't complete").and have_text("(checked on Dec 25, 2026)")
    end

    it "ranks the types by the median return of their funds", :aggregate_failures do
      { "VIG" => 100, "DGRO" => 80, "VTV" => 90, "IWD" => 80, "IVE" => 80, "SPYV" => 80, "IUSV" => 80, "GLD" => 50 }
        .each { |symbol, start| seed(:etf, symbol, symbol, 2025 => start) }
      visit "/etfs"

      expect(page).to have_text("Since the start of 2026, in 1 of these 2 types, the median fund has beaten the S&P 500, which has returned +20.0%.")
      expect(rows.first(2)).to eq(["Value ETFs VTV, IWD, IVE and 4 more +50.0% — — —", "Dividend ETFs SCHD, VIG, VYM and 5 more +20.0% — — —"])
      expect(rows).to include("Gold, commodity and bitcoin ETFs GLD, IAU, IBIT and 3 more — — — —")
      expect(page).to have_text("A dash means that fewer than 5 funds of the type existed at the start.")
    end

    it "ranks them over another period, and leads to the other types", :aggregate_failures do
      visit "/etfs/dividend"
      click_link "10 years"
      expect(page).to have_text("Over the past ten years, none of these 2 funds has beaten the S&P 500, which has returned +200%.")
      expect(page).to have_css("link[rel=canonical][href$='/etfs/dividend']", visible: :all)

      expect(page).to have_no_link("Dividend ETFs", exact: true)
      within("ul", text: "Growth ETFs") do
        expect(page).to have_link("Largest ETFs", href: "/largest-etfs").and have_link("Growth ETFs", href: "/etfs/growth")
      end
    end

    it "reads in French, from the page of the largest funds", :aggregate_failures do
      visit "/fr/largest-etfs"
      click_link "ETF américains par type"
      expect(page).to have_css("h1", exact_text: "ETF cotés aux États-Unis, par type")
      click_link "ETF de dividendes"

      expect(page).to have_css("h1", exact_text: "ETF de dividendes aujourd'hui")
      expect(page).to have_text(/Depuis le début de 2026, 1 de ces 3 fonds a battu le S&P 500, dont la performance est de \+20,0.%\. Leur performance médiane est de \+20,0.%\./)
      expect(page).to have_link("← ETF américains par type", href: "/fr/etfs")
    end

    it "is linked from the page of each fund" do
      visit "/fr/instruments/SCHD"
      find("a", text: /\AClassement.: ETF de dividendes\z/).click

      expect(page).to have_current_path("/fr/etfs/dividend")
    end
  end

  context "with a phone 320 pixels wide", :js do
    after { clear_emulated_width }

    it "keeps the returns inside the table", :aggregate_failures do
      emulate_width(320)
      visit "/fr/etfs/dividend"

      expect(page).to have_link("SCHD Schwab US Dividend Equity ETF", normalize_ws: true)
      expect(evaluate_script("(box => box.scrollWidth - box.clientWidth)(document.querySelector('.group-returns'))")).to eq(0)
    end
  end
end
