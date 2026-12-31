# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The year after a good or a bad year" do
  include ActiveSupport::Testing::TimeHelpers

  # The change of the S&P 500 in each year from 2017 to December 21, 2026; the CAC 40 stops a year earlier.
  let(:changes) { [-10, 25, 4, -20, 5, 6, 30, -6, 8, 7] }

  before do
    travel_to(Date.new(2026, 12, 22))
    seed_index("^GSPC", changes, last: Date.new(2026, 12, 21))
    seed_index("^FCHI", changes[0..-2], last: Date.new(2025, 12, 31))
  end

  def seed_index(symbol, changes, last:)
    closes = changes.reduce([1000.0]) { |all, change| [*all, all.last * (1 + (change / 100.0))] }
    dates = Array.new(changes.size) { |i| Date.new(2016 + i, 12, 30) } << last
    seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
  end

  def names = all("h2 a").map(&:text)
  def facts = first("h2 + ul").all("li").map(&:text)
  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and says what followed years like this one", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "After a good or a bad year" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(facts).to eq(["2026, up to the close of Dec 21, 2026: +7.0%",
                           "After earlier years between 0% and +10%, the next year rose in 2 of 3. After any year: 6 of 8.",
                           "If 2026 ends higher, it will be the 2nd year of gains in a row. After 2 gains in a row, the next year rose in 1 of 2."])
      expect(rows(0)).to eq(["+20% or more | 1 of 2 | −1.0% | −6.0% 2024", "0% to +10% | 2 of 3 | +5.3% | −20.0% 2020",
                             "−10% to 0% | 2 of 2 | +16.5% | +8.0% 2025", "Below −10% | 1 of 1 | +5.0% | +5.0% 2021",
                             "Any year | 6 of 8 | +6.5% | −20.0% 2020"])
      expect(rows(1)).to eq(["1 gain | 2 of 2 | +5.0% | +4.0% 2019", "2 gains in a row | 1 of 2 | +5.0% | −20.0% 2020",
                             "3 gains in a row | 0 of 1 | −6.0% | −6.0% 2024", "1 fall | 2 of 2 | +6.5% | +5.0% 2021"])
      expect(page).to have_text("A run that may have begun before 2017, our first year, is left out.", count: 2)
    end

    it "lists every year from best to worst beside the next one, and marks the year under way", :aggregate_failures do
      visit "/next-year-returns"

      expect(rows(2)).to eq(["2023 | +30.0% | −6.0%", "2018 | +25.0% | +4.0%", "2025 | +8.0% | +7.0%*", "2026 | +7.0%* | —",
                             "2022 | +6.0% | +30.0%", "2021 | +5.0% | +6.0%", "2019 | +4.0% | −20.0%", "2024 | −6.0% | +8.0%",
                             "2017 | −10.0% | +25.0%", "2020 | −20.0% | +5.0%"])
      expect(page).to have_text("* Up to the close of Dec 21, 2026.").and have_text("* Up to the close of", count: 1)
      expect(page.text.index("90 stocks")).to be < page.text.index("CAC 40 closes start")
      expect(page).to have_text("may be chance").and have_text("without dividends")
    end

    it "draws what the next year did from the best finished year to the worst", :aggregate_failures do
      visit "/next-year-returns"

      expect(small_chart).to include(label: "S&P 500: what the next year did, from the best year to the worst",
                                     legend: ["Next year", "That year"])
      expect(small_chart[:readings].flatten).to eq(["2023 · Next year −6.0% · That year +30.0%", "2018 · Next year +4.0% · That year +25.0%",
                                                    "2022 · Next year +30.0% · That year +6.0%", "2021 · Next year +6.0% · That year +5.0%",
                                                    "2019 · Next year −20.0% · That year +4.0%", "2024 · Next year +8.0% · That year −6.0%",
                                                    "2017 · Next year +25.0% · That year −10.0%", "2020 · Next year +5.0% · That year −20.0%"])
      expect(small_chart[:names]).to eq(["Best year", "Worst year"])
      expect(page).to have_css(".small-chart-title", text: "What the next year did, from the best year to the worst")
    end

    it "draws nothing with a single year to compare", :aggregate_failures do
      Asset.destroy_all
      seed_index("^GSPC", [-10, 25], last: Date.new(2018, 12, 31))
      visit "/next-year-returns"

      expect(page).to have_css("h2", text: "S&P 500").and have_no_css(".small-chart")
    end

    it "puts the CAC 40 first in French, and opens from its guide", :aggregate_failures do
      visit "/fr/articles/performance-cac-40-historique"
      click_link "ce que la Bourse a fait après une bonne ou une mauvaise année"

      expect(page).to have_current_path("/fr/next-year-returns")
      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(facts).to eq(["2025 : +8,0 %",
                           "Après les années passées entre 0 % et +10 %, l'indice a monté l'année suivante 2 fois sur 3. " \
                           "Après une année quelconque : 6 fois sur 8."])
      expect(small_chart[:label]).to eq("CAC 40\u00A0: ce qu'a fait l'année suivante, de la meilleure année à la pire")
      expect(small_chart[:legend]).to eq(["Année d'après", "Cette année-là"])
      expect(rows(1).second).to eq("2 hausses de suite | 1 sur 2 | +5,0 % | −20,0 % 2020")
    end

    it "speaks of the last full year before December, and gives the year so far", :aggregate_failures do
      Asset.find_by_symbol("^GSPC").asset_values.find_by(date: Date.new(2026, 12, 21)).update!(date: Date.new(2026, 11, 20))
      visit "/next-year-returns"

      expect(facts.first).to eq("2025: +8.0%")
      expect(facts.last).to eq("2026, up to the close of Nov 20, 2026: +7.0%")
    end

    { Date.new(2023, 1, 3) => "2022 was", Date.new(2022, 12, 21) => "If 2022 ends lower, it will be" }.each do |today, start|
      it "gives a year's place in a run of falls, read on #{today}" do
        travel_to(today)
        Asset.destroy_all
        seed_index("^GSPC", [5, -5, -5, 5, -5, -5], last: [today - 1, Date.new(2022, 12, 30)].min)
        visit "/next-year-returns"

        expect(facts.last).to eq("#{start} the 2nd year of falls in a row. After 2 falls in a row, the next year rose in 1 of 1.")
      end
    end

    it "says that the longest runs may be longer still", :aggregate_failures do
      travel_to(Date.new(2027, 1, 4))
      Asset.destroy_all
      seed_index("^GSPC", [-1, 1, 1, 1, 1, 1, -1, -1, -1, 1], last: Date.new(2026, 12, 31))
      visit "/next-year-returns"

      expect(rows(1).map { |row| row.split(" | ").first })
        .to eq(["1 gain", "2 gains in a row", "3 gains in a row", "4 gains in a row", "5 gains in a row or more",
                "1 fall", "2 falls in a row", "3 falls in a row or more"])
    end

    it "says so without prices" do
      Asset.destroy_all
      visit "/next-year-returns"

      expect(page).to have_text("We don't have enough closing prices to compare two years yet.")
    end
  end

  context "with a narrow phone", :js do
    after { clear_emulated_width }

    it "names both ends of the chart in larger text", :aggregate_failures do
      sizes = %w[125% 200%]
      emulate_width(320)
      { "/next-year-returns" => ["Best year", "Worst year"],
        "/fr/next-year-returns" => ["La meilleure", "La pire"] }.each do |path, ends|
        visit path
        sizes.each do |size|
          page.execute_script("document.documentElement.style.fontSize = arguments[0]", size)
          expect(first(".small-chart-names").all("span").map(&:text)).to eq(ends), "#{path} at #{size}"
        end
      end
    end

    it "fits its tables in both languages", :aggregate_failures do
      emulate_width(320)
      %w[/next-year-returns /fr/next-year-returns].each do |path|
        visit path
        expect(page).to have_css("table", minimum: 6)
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0))
      end
    end
  end
end
