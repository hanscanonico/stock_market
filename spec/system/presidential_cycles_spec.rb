# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Presidential cycle" do
  include ActiveSupport::Testing::TimeHelpers

  # The S&P 500 at the end of each year: 2021 +10%, 2022 -10%, 2023 +20%, 2024 +5%, 2025 +10%, then 2026 so far. Before the
  # last ten terms, 1981 +30%, 1982 +10%, 1983 -4%, 1984 -5%.
  let(:closes) do
    { 1980 => 50.0, 1981 => 65.0, 1982 => 71.5, 1983 => 68.64, 1984 => 65.208,
      2020 => 100.0, 2021 => 110.0, 2022 => 99.0, 2023 => 118.8, 2024 => 124.74, 2025 => 137.214, 2026 => 144.0747 }
  end

  before { travel_to Time.zone.local(2026, 12, 22, 12) }

  def seed_index
    dates = closes.to_h { |year, close| [Date.new(year, 12, year == 2026 ? 21 : 30), close] }
    seed_asset_values(create(:index, symbol: "^GSPC"), dates.keys) { |date, _i| { open: dates[date], close: dates[date] } }
  end

  def rows = all("tbody tr, tfoot tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and shows each year of a term, then every term", :aggregate_failures do
      seed_index
      visit "/market-statistics"
      within("main") { click_link "Presidential cycle" }

      expect(page).to have_text("2026 is the second year of the term that began in 2025, and 2027 will be a third year.")
      expect(page).to have_text("The S&P 500 is at +5.0% for 2026, at the close of Dec 21, 2026.")
      expect(page).to have_text("Highest average since 1929: the first year (+16.7%). Over the last 10 full terms: the third year (+20.0%).")
      expect(rows).to eq(["1st year, after the election | 100% | 100% | +16.7% | +10.0%",
                          "2nd year, midterm elections | 50% | 0% | 0.0% | −10.0%",
                          "3rd year | 50% | 100% | +8.0% | +20.0%", "4th year, election | 50% | 100% | 0.0% | +5.0%",
                          "Any year | 67% | 75% | +7.3% | +6.3%",
                          "2025–2028 | +10.0% | — | — | —", "2021–2024 | +10.0% | −10.0% | +20.0% | +5.0%",
                          "1981–1984 | +30.0% | +10.0% | −4.0% | −5.0%"])
      expect(small_chart).to eq(
        label: "S&P 500: average change of each year of the term, since 1929 and over the last 10 terms",
        legend: ["since 1929", "last 10 terms"], scale: %w[−10% 0% +10% +20%], names: %w[1st 2nd 3rd 4th],
        readings: ["1st year, after the election · since 1929 +16.7% · last 10 terms +10.0%",
                   "2nd year, midterm elections · since 1929 0.0% · last 10 terms −10.0%",
                   "3rd year · since 1929 +8.0% · last 10 terms +20.0%", "4th year, election · since 1929 0.0% · last 10 terms +5.0%"]
      )
    end

    it "reads in French, before the first close of a new year", :aggregate_failures do
      seed_index
      travel_to Time.zone.local(2027, 1, 1, 12)
      visit "/fr/presidential-cycle"

      expect(page).to have_text("2027 est la troisième année du mandat commencé en 2025, et 2028 sera une quatrième année.")
      expect(page).to have_no_text("Le S&P 500 affiche")
      expect(page).to have_text("Moyenne la plus haute depuis 1929 : la première année (+16,7 %).")
      expect(small_chart).to include(legend: ["depuis 1929", "10 derniers mandats"], names: %w[1re 2e 3e 4e])
    end

    it "explains itself before the first prices arrive" do
      visit "/presidential-cycle"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "fits the page and scrolls the wide table inside its frame", :aggregate_failures do
      seed_index
      emulate_width(320)
      visit "/fr/presidential-cycle"

      expect(page).to have_css(".period-table-container", count: 2)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth > e.clientWidth)(document.querySelector('.period-table-container'))")).to be(true)
    end
  end
end
