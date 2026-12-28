# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The S&P 500 in a currency, year by year" do
  include ActiveSupport::Testing::TimeHelpers

  let(:year_ends) { [Date.new(2022, 12, 30), Date.new(2023, 12, 29), Date.new(2024, 12, 31), Date.new(2025, 12, 31), Date.new(2026, 12, 18)] }

  before do
    travel_to(Time.zone.local(2026, 12, 20, 12))
    history(:foreign_exchange, "GBPUSD=X", [1.0, 1.25, 1.0, 1.25, 1.2], base_currency: "GBP", quote_currency: "USD")
    history(:foreign_exchange, "USDCAD=X", [1.25, 1.25, 1.5, 1.2, 1.2], base_currency: "USD", quote_currency: "CAD")
    history(:index, "^SP500TR", [100, 120, 132, 198, 217.8])
  end

  def history(type, symbol, closes, **)
    asset = create(type, symbol: symbol, name: symbol, currency: "USD", **)
    seed_asset_values(asset, year_ends) { |_date, i| { close: closes[i] } }
    asset.refresh_price_cache!
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "gives each full year in pounds, in dollars and for the dollar itself", :aggregate_failures do
      visit "/market-statistics"
      click_link "S&P 500 in your currency"
      click_link "in pounds"

      expect(page).to have_css("h1", exact_text: "The S&P 500 in pounds, year by year")
      expect(all("thead th").map(&:text)).to eq(["Year", "In pounds", "In US dollars", "US dollar"])
      expect(table_rows).to eq(["2025 +20.0% +50.0% −20.0%", "2024 +37.5% +10.0% +25.0%", "2023 −4.0% +20.0% −20.0%"])
      expect(small_chart).to eq(
        label: "S&P 500: return of each year in pounds and in US dollars",
        legend: ["in pounds", "in US dollars"], scale: %w[0% +20% +40%], names: ["2025"],
        readings: ["2023 · in pounds −4.0% · in US dollars +20.0%", "2024 · in pounds +37.5% · in US dollars +10.0%",
                   "2025 · in pounds +20.0% · in US dollars +50.0%"]
      )
      expect(page).to have_css("nav a[aria-current]", text: "Statistics")
    end

    it "sums the years up, and gives the running one apart", :aggregate_failures do
      visit "/sp-500-in-pounds"

      expect(page).to have_text("Since the start of 2026, the S&P 500 has returned +14.6% in pounds, and +10.0% in US dollars. " \
                                "At the close of Dec 18, 2026.", normalize_ws: true)
      expect(page).to have_text("From 2023 to 2025, it returned +16.6% a year on average in pounds, and +25.6% in US dollars, dividends included. " \
                                "The US dollar rose against the pound in 1 of these 3 years, which added to the return, and fell in 2, " \
                                "which took from it. The widest gap was in 2025: +20.0% in pounds, against +50.0% in US dollars.")
    end

    it "reads a pair quoted the other way round, and leads to the stocks in that currency", :aggregate_failures do
      visit "/sp-500-in-canadian-dollars"
      expect(table_rows).to eq(["2025 +20.0% +50.0% −20.0%", "2024 +32.0% +10.0% +20.0%", "2023 +20.0% +20.0% 0.0%"])

      click_link "US stocks in Canadian dollars"
      expect(page).to have_current_path("/us-stocks-in-canadian-dollars")
    end

    it "reads in French, and its links stay in French", :aggregate_failures do
      visit "/fr/sp-500-in-pounds"

      expect(page).to have_css("h1", exact_text: "Le S&P 500 en livres sterling, année par année")
      expect(page).to have_text(/la performance du S&P 500 est de \+14,6.% en livres sterling, et de \+10,0.% en dollars américains\./)
      expect(page).to have_text("Le dollar américain a monté face à la livre sterling sur 1 de ces 3 années, ce qui a ajouté à la performance, et baissé sur 2, ce qui en a retiré.")
      expect(page).to have_link("en dollars canadiens", href: "/fr/sp-500-in-canadian-dollars")
        .and have_link("Les actions américaines en livres sterling", href: "/fr/us-stocks-in-pounds")
    end

    it "says so without the history of a currency, and knows no other" do
      visit "/sp-500-in-rupees"

      expect(page).to have_text("The S&P 500 in Indian rupees, year by year").and have_no_css("table")
      expect(page.driver.get("/sp-500-in-shells").status).to eq(404)
    end

    it "leaves the running year out until its first close", :aggregate_failures do
      travel_to(Time.zone.local(2027, 1, 2, 12))
      Assets::Value.where(date: year_ends.last).update_all(date: Date.new(2026, 12, 31))
      Asset.find_each(&:refresh_price_cache!)
      visit "/sp-500-in-pounds"

      expect(page).to have_no_text("Since the start of")
      expect(table_rows.first).to eq("2026 +14.6% +10.0% +4.2%")
    end
  end

  it "fits a 320 px phone, even with the longest name of a currency", :js do
    history(:foreign_exchange, "USDAUD=X", [1.25, 1.25, 1.5, 1.2, 1.2], base_currency: "USD", quote_currency: "AUD")
    emulate_width(320)
    visit "/fr/sp-500-in-australian-dollars"

    expect(page).to have_css("th", text: "En dollars australiens")
    expect(page.evaluate_script(<<~JS)).to eq([0, 0])
      [document.documentElement, document.querySelector(".period-table-container")].map(box => box.scrollWidth - box.clientWidth)
    JS
  ensure
    clear_emulated_width
  end
end
