# frozen_string_literal: true

require "rails_helper"

RSpec.describe "January effect" do
  include ActiveSupport::Testing::TimeHelpers

  # Small companies gain 5% each January and lose 2% each June, large ones gain 3% each January.
  def seed_prices(until_date)
    months = (0..).lazy.map { |i| Date.new(2023, 12, 1) >> i }.take_while { |month| month.end_of_month <= until_date }.to_a
    { "^RUT" => { 1 => 1.05, 6 => 0.98 }, "^GSPC" => { 1 => 1.03 } }.each do |symbol, moves|
      close = 1000.0
      seed_asset_values(create(:index, symbol: symbol), months.map(&:end_of_month)) { |date, _i| { close: close *= moves.fetch(date.month, 1) } }
    end
  end

  def table_rows(position) = all("table")[position].all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics with the answer, each month and each January", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 9))
      seed_prices(Date.new(2026, 11, 30))
      visit "/market-statistics"
      within("main") { click_link "January effect" }

      expect(page).to have_current_path("/january-effect")
      expect(page).to have_css("h1", text: "The January effect, year by year", exact_text: true)
      expect(page).to have_text("Since 2024, small companies did better in 3 of 3 Januaries. The average gap was +2.00 points.")
      expect(page).to have_text("their best month on average was January (+2.00 points) and their worst was June (−2.00).")
      expect(table_rows(0).values_at(0, 5)).to eq(["January +5.00% +3.00% +2.00 100%", "June −2.00% 0.00% −2.00 0%"])
      expect(table_rows(1)).to eq(["2026 +5.0% +3.0% +2.0", "2025 +5.0% +3.0% +2.0", "2024 +5.0% +3.0% +2.0"])
      expect(page).to have_text("Up to the end of November 2026. Under each gap: the share of years when small companies did better.")
      expect(page).to have_no_css("#live_indexes, [id^=study_now_]")
    end

    it "draws the gap of each month and of each January, in points", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 9))
      seed_prices(Date.new(2026, 11, 30))
      visit "/january-effect"

      months, years = [0, 1].map { small_chart(it) }
      expect(months).to include(label: "Small companies' average lead over large ones, in points", names: Date::ABBR_MONTHNAMES.compact)
      expect(months[:readings].flatten.values_at(0, 1, 5)).to eq(["January · +2.00", "February · 0.00", "June · −2.00"])
      expect(years[:label]).to eq("Small companies' lead over large ones each January, in points")
      expect(years).to include(names: ["2025"], readings: [["2024 · +2.0"], ["2025 · +2.0"], ["2026 · +2.0"]])
      expect((months[:scale] + years[:scale]).join).not_to include("%")
    end

    it "draws no single January" do
      travel_to(Time.utc(2024, 3, 5, 9))
      seed_prices(Date.new(2024, 2, 29))
      visit "/january-effect"

      expect(page).to have_css(".small-chart", count: 1)
    end

    it "follows the January under way, in French", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 15, 9))
      seed_prices(Date.new(2026, 12, 31))
      { "^RUT" => 1.01, "^GSPC" => 0.99 }.each do |symbol, move|
        asset = Asset.find_by_symbol(symbol)
        december = asset.asset_values.maximum(:date)
        seed_asset_values(asset, [Date.new(2027, 1, 14)]) { { close: asset.asset_values.find_by(date: december).close * move } }
      end
      visit "/fr/january-effect"

      expect(page).to have_title(/\AEffet janvier\u00a0: petites et grandes valeurs depuis 1988/)
      expect(page).to have_text("Janvier 2027 : +1,0 %, à la clôture du 14 janvier 2027.", normalize_ws: true)
      expect(page).to have_text("Janvier 2027 : −1,0 %, à la clôture du 14 janvier 2027.", normalize_ws: true)
      expect(page).to have_text("les petites entreprises ont fait mieux lors de 3 mois de janvier sur 3")
      expect(small_chart[:readings].flatten.first).to eq("Janvier · +2,00")
      expect(page.html).to include("fiscale\u00a0: les investisseurs")
    end

    it "is linked from the January barometer, and explains itself before the first prices", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 9))
      visit "/january-effect"
      expect(page).to have_text("No closing prices yet.")

      seed_prices(Date.new(2026, 11, 30))
      visit "/january-barometer"
      within("main") { click_link "January effect" }
      expect(page).to have_current_path("/january-effect")
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits both tables on the page", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 9))
      seed_prices(Date.new(2026, 11, 30))
      emulate_width(320)

      %w[/january-effect /fr/january-effect].each do |path|
        visit path
        expect(page).to have_css(".period-table-container", count: 2)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to eq([0, 0])
      end
    end
  end
end
