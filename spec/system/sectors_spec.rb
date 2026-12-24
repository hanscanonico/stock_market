# frozen_string_literal: true

require "rails_helper"

RSpec.describe "S&P 500 sectors" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.zone.local(2026, 12, 22, 12))
    sector(:index, "^SP500TR", 2016 => 40, 2021 => 80, 2023 => 90, 2024 => 100, 2025 => 100)
    sector(:etf, "XLK", 2016 => 20, 2021 => 60, 2023 => 80, 2024 => 100, 2025 => 110)
    sector(:etf, "XLE", 2016 => 80, 2021 => 60, 2023 => 100, 2024 => 90, 2025 => 80)
    sector(:etf, "XLY", 2023 => 100, 2024 => 104, 2025 => 118)
  end

  # A close at the end of each year, then 120 at the newest session.
  def sector(type, symbol, closes)
    asset = create(type, symbol: symbol, currency: "USD")
    dates = closes.keys.map { |year| Date.new(year, 12, year < 2023 ? 20 : 31) } << Date.new(2026, 12, 21)
    seed_asset_values(asset, dates) { |_date, i| { close: [*closes.values, 120][i] } }
    asset.update!(current_price: 120, current_price_date: dates.last)
  end

  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and ranks the sectors beside the index", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "S&P 500 sectors" }

      expect(page).to have_css("h1", text: "S&P 500 sectors in 2026, and over 1, 5 and 10 years")
      expect(page).to have_text("Since the start of 2026, 1 of 3 sectors has beaten the S&P 500, whose return is +20.0%.")
      expect(rows(0).map { |row| row[/\A.*?\)/] }).to eq(["Energy (XLE)", "Technology (XLK)", "Consumer discretionary (XLY)"])
      expect(rows(0).first).to end_with("+50.0% — +100% +50%")
    end

    it "ranks them over another period", :aggregate_failures do
      visit sectors_path
      click_link "10 years"

      expect(page).to have_text("Over the past ten years, 1 of 2 sectors has beaten the S&P 500, whose return is +200%.")
      expect(rows(0).map { |row| row[/\((\w+)\)/, 1] }).to eq(%w[XLK XLE XLY])
      expect(page).to have_css("link[rel=canonical][href$='/sp-500-sectors']", visible: :all)
    end

    it "shows the best and worst sector of each year, and what they did next", :aggregate_failures do
      create(:stock, current_price_date: Date.new(2026, 12, 21))
      visit sectors_path

      expect(page).to have_text("The best sector of a year beat the S&P 500 the year after 1 times out of 1, and the worst sector 0 times out of 1, " \
                                "for the years 2024 to 2024. The best sector never came first again.")
      expect(rows(1)).to eq(["2025 Consumer discretionary +13.5% Energy −11.1% 0.0%",
                             "2024 Technology +25.0% then +10.0% Energy −10.0% then −11.1% +11.1%"])
      expect(page).to have_link("2024", href: "/markets/2024").and have_link("2025", href: "/markets/2025")
    end

    it "reads in French, and leads to the changes of the day and back", :aggregate_failures do
      visit "/fr/sp-500-sectors"
      expect(page).to have_text(/Depuis le début de 2026, 1 secteur sur 3 a battu le S&P 500, dont la performance est de \+20,0.%/)
      expect(rows(1).last).to match(/\A2024 Technologie \+25,0.% puis \+10,0.% Énergie −10,0.% puis −11,1.% \+11,1.%\z/)

      click_link "Leurs variations du jour"
      expect(page).to have_current_path("/fr/markets-today", ignore_query: true)
      click_link "Leurs performances sur 1, 5 et 10 ans"
      expect(page).to have_current_path("/fr/sp-500-sectors")
    end

    it "keeps its table if the index has no price", :aggregate_failures do
      Asset.find_by!(symbol: "^SP500TR").destroy!
      visit sectors_path

      expect(rows(0).size).to eq(3)
      expect(page).to have_no_text("beaten the S&P 500").and have_no_text("The best and worst sector of each year")
    end

    it "says so without prices" do
      Asset.destroy_all
      visit sectors_path

      expect(page).to have_text(I18n.t("movers.no_prices")).and have_no_css("table")
    end
  end

  context "with a narrow phone", :js do
    after { clear_emulated_width }

    it "fits both tables", :aggregate_failures do
      Asset.find_by!(symbol: "XLE").update!(symbol: "XLC")
      emulate_width(320)
      ["/sp-500-sectors", "/fr/sp-500-sectors"].each do |path|
        visit path
        expect(page).to have_css("table", count: 2)
        expect(page.evaluate_script("[...document.querySelectorAll('table')].every(table => table.scrollWidth <= 288)")).to be(true)
      end
    end
  end
end
