# frozen_string_literal: true

require "rails_helper"

RSpec.describe "US stocks by industry" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.zone.local(2026, 12, 22, 12))
    seed(:index, "^SP500TR", "S&P 500 with dividends", 2016 => 40, 2021 => 80, 2025 => 100)
    seed(:stock, "NVDA", "NVIDIA Corporation", 2016 => 2, 2021 => 60, 2025 => 100)
    seed(:stock, "MU", "Micron Technology Inc.", 2016 => 60, 2021 => 100, 2025 => 50)
    seed(:stock, "INTC", "Intel Corporation", 2021 => 240, 2025 => 150)
    seed(:stock, "JPM", "JPMorgan Chase & Co.", 2025 => 110)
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

    it "opens from the list of statistics, and ranks the stocks of a group beside the index", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "US stocks by industry" }
      expect(page).to have_css("h1", exact_text: "US stocks by industry and theme").and have_text("NVDA, TSM, AVGO and 25 more")

      click_link "Semiconductor stocks"
      expect(page).to have_css("h1", exact_text: "Semiconductor stocks today").and have_text("Companies that design chips, make them,")
      expect(page).to have_text("Since the start of 2026, 1 of these 3 stocks has beaten the S&P 500, which has returned +20.0%. Their median return is +20.0%.")
      expect(rows).to eq(["MU Micron Technology Inc. $120.00 +140.00% +140.0% — +20% +100%",
                          "NVDA NVIDIA Corporation $120.00 +20.00% +20.0% — +100% +5,900%",
                          "INTC Intel Corporation $120.00 −20.00% −20.0% — −50% —"])
      expect(page).to have_text("the list isn't complete").and have_text("(checked on Dec 25, 2026)")
    end

    it "ranks the groups by the median return of their stocks", :aggregate_failures do
      { "AAPL" => 80, "MSFT" => 90, "GOOGL" => 100, "META" => 110, "BABA" => 80, "PDD" => 80, "JD" => 80, "NTES" => 80, "KC" => 80,
        "MCD" => 99.97, "SBUX" => 99.97, "CMG" => 99.97, "YUM" => 90, "DPZ" => 120 }.each { |symbol, start| seed(:stock, symbol, symbol, 2025 => start) }
      visit "/stocks"

      expect(page).to have_text("Since the start of 2026, in 1 of these 4 groups, the median stock has beaten the S&P 500, which has returned +20.0%.")
      expect(rows.first(4)).to eq(["Chinese stocks listed in the US BABA, PDD, JD and 4 more +50.0% — — —",
                                   "Restaurant stocks MCD, SBUX, CMG and 5 more +20.0% — — —",
                                   "AI stocks NVDA, MSFT, GOOGL and 23 more +20.0% — — —",
                                   "Magnificent Seven stocks NVDA, AAPL, MSFT and 4 more +20.0% — — —"])
      expect(rows).to include("Aerospace and defense stocks BA, LMT, RTX and 9 more — — — —")
      expect(rows.size).to eq(StockGroup.all.size)
      expect(page).to have_text("At the close of Dec 21, 2026.").and have_text("A dash means that fewer than 5 stocks of the group were listed at the start.")

      click_link "5 years"
      expect(rows).to eq(rows.sort)
    end

    it "ranks them over another period, and leads to the other groups", :aggregate_failures do
      visit "/stocks/semiconductors"
      click_link "10 years"
      expect(page).to have_text("Over the past ten years, 1 of these 2 stocks has beaten the S&P 500, which has returned +200%.")
      expect(rows.map { |row| row[/\A\w+/] }).to eq(%w[NVDA MU INTC])
      expect(page).to have_css("link[rel=canonical][href$='/stocks/semiconductors']", visible: :all)

      expect(page).to have_no_link("Semiconductor stocks", exact: true)
      click_link "US bank stocks"
      expect(page).to have_css("h1", exact_text: "US bank stocks today")
      expect(rows).to eq(["JPM JPMorgan Chase & Co. $120.00 +9.09% +9.1% — — —"])
    end

    it "reads in French", :aggregate_failures do
      visit "/fr/stocks"
      expect(page).to have_css("h1", exact_text: "Actions cotées aux États-Unis, par secteur d'activité et par thème")
      click_link "Actions des semi-conducteurs"

      expect(page).to have_css("h1", exact_text: "Actions des semi-conducteurs aujourd'hui")
      expect(page).to have_text(/Depuis le début de 2026, 1 de ces 3 actions a battu le S&P 500, dont la performance est de \+20,0.%\. Leur performance médiane est de \+20,0.%\./)
      expect(page).to have_link("← Actions par secteur d'activité", href: "/fr/stocks")
    end

    it "says so for a group without prices", :aggregate_failures do
      visit "/stocks/restaurants"
      expect(page).to have_text("No closing prices yet.")
      expect(page).to have_no_css(".group-returns")
    end
  end

  context "with a phone 320 pixels wide", :js do
    after { clear_emulated_width }

    it "keeps the longest returns inside the table" do
      closes = { Date.new(2016, 12, 20) => 2, Date.new(2021, 12, 20) => 10, Date.new(2025, 12, 19) => 45, Date.new(2025, 12, 31) => 45, Date.new(2026, 12, 21) => 120 }
      amd = create(:stock, symbol: "AMD", name: "Advanced Micro Devices", currency: "USD")
      seed_asset_values(amd, closes.keys) { |date, _i| { close: closes.fetch(date) } }
      amd.update!(current_price: 120, current_price_date: closes.keys.last)
      emulate_width(320)
      visit "/fr/stocks/semiconductors"

      expect(page).to have_text(/\+166,7.%\s\+166,7.%\s\+1.100.%\s\+5.900.%/)
      expect(evaluate_script("(box => box.scrollWidth - box.clientWidth)(document.querySelector('.group-returns'))")).to eq(0)
    end
  end
end
