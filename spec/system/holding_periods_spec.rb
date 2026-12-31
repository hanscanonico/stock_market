# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Returns by holding period" do
  include ActiveSupport::Testing::TimeHelpers

  before { with_month_ends(create(:index, symbol: "^SP500TR"), Date.new(2004, 1)..Date.new(2016, 2)) { |i| i == 144 ? 50.0 : 100.0 + i } }

  # The last month is under way.
  def with_month_ends(asset, months)
    dates = months.select { |date| date.day == 1 }.map(&:end_of_month)
    dates[-1] = dates.last.change(day: 15)
    seed_asset_values(asset, dates) { |_date, i| { open: yield(i), close: yield(i) } }
  end

  def import_fund = with_month_ends(create(:etf, symbol: "CAC.PA", currency: "EUR"), Date.new(2015, 11)..Date.new(2016, 2)) { 20.0 }
  def names = all("h2 a").map(&:text)
  def table_rows = all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer and says how often each length lost money", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Returns by holding period" }

      expect(page).to have_css("h1", text: "S&P 500 and CAC 40: returns by holding period").and have_text("Up to the end of January 2016.")
      expect(page).to have_text("One of the 25 periods of 10 years ended in a loss. It started at the end of January 2006: −8.7% a year.")
      expect(table_rows).to include(a_string_starting_with("10 years | 4% 1 of 25 | −8.7% | "))
      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("Up to the end of November 2015.")
    end

    it "draws the returns of each length, from the worst to the best with the median across", :aggregate_failures do
      visit "/holding-periods"

      expect(small_chart).to eq(
        label: "S&P 500: worst, median and best yearly return, by number of years held",
        legend: ["from the worst to the best", "median"], scale: %w[−60% −40% −20% 0%], names: %w[1 5 10],
        readings: ["1 year · worst −78.4% · median +7.2% · best +12.0%", "5 years · worst −22.9% · median +7.3% · best +9.9%",
                   "10 years · worst −8.7% · median +7.6% · best +8.2%"]
      )
      expect(first(".column-chart-marks")["d"]).to eq("M12.17,5.3h9.0M45.5,5.2h9.0M78.83,4.9h9.0")
    end

    it "puts the CAC 40 first in French", :aggregate_failures do
      import_fund
      visit "/fr/holding-periods"

      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(first("thead").all("th").map { |header| header.text.squish }).to eq(["Durée", "En perte", "Pire par an", "Médiane par an", "Meilleur par an"])
      expect(table_rows.first).to eq("1 an | 30 % 98 sur 325 | −42,6 % | +13,5 % | +90,9 %")
      expect(page).to have_text("24 des 217 périodes de 10 ans ont fini en perte. La pire a commencé fin août 2000 : −3,2 % par an.")
    end

    context "with US consumer prices" do
      # Faster than the index, so each period lost after inflation. October 2010 was never published.
      before do
        travel_to(Time.zone.local(2016, 2, 20))
        store_us_prices(Date.new(2004, 1), Array.new(144) { |i| 100.0 + (2 * i) unless i == 81 })
      end

      it "puts the share of losses after inflation beside the one as quoted, for the S&P 500 alone", :aggregate_failures do
        import_fund
        visit "/holding-periods"

        expect(first("thead").all("th").map { |header| header.text.squish })
          .to eq(["Held for", "Ended in a loss", "After inflation in a loss", "Worst a year", "Median a year", "Best a year"])
        expect(table_rows).to include(a_string_starting_with("10 years | 4% 1 of 25 | 100% 24 of 24 | −8.7% | "))
        expect(all("thead").last.all("th").size).to eq(5)
        expect(page).to have_text("divided by the US consumer price index of that month, up to the end of December 2015. The CAC 40 has no such column")
        expect(page).to have_text("Inflation: the US consumer price index (CPI-U, all items) of the Bureau of Labor Statistics, read on February 20, 2016. " \
                                  "No index was published for October 2010: that month takes the level of the one before. " \
                                  "BLS.gov cannot vouch for the data or analyses derived from these data after the data have been retrieved from BLS.gov.")
      end

      it "has no column while the months stored stop years ago, as in a first fill", :aggregate_failures do
        ConsumerPrice.where(month: Date.new(2010, 1)..).delete_all
        visit "/holding-periods"

        expect(page).to have_text("Inflation, taxes and dealing costs are not deducted").and have_no_text("After inflation")
        expect(page).to have_no_text("BLS.gov")
      end

      it "says the same in French" do
        visit "/fr/holding-periods"

        expect(table_rows).to include(a_string_starting_with("10 ans | 4 % 1 sur 25 | 100 % 24 sur 24 | "))
        expect(page).to have_text("lu le 20 février 2016. Aucun indice n'a été publié pour octobre 2010 : ce mois prend le niveau du précédent. " \
                                  "Le BLS demande de citer cette phrase : « BLS.gov cannot vouch")
      end
    end

    it "says inflation is not deducted without consumer prices", :aggregate_failures do
      visit "/holding-periods"

      expect(page).to have_text("Inflation, taxes and dealing costs are not deducted").and have_no_text("After inflation")
      expect(page).to have_no_text("BLS.gov")
    end

    it "opens from the guide for beginners" do
      visit "/fr/articles/investir-en-bourse"
      click_link "ce qu'ont donné le CAC 40 et le S&P 500 sur 1 à 20 ans"

      expect(page).to have_current_path("/fr/holding-periods")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "fits the page and keeps the share of losses in view", :aggregate_failures do
      emulate_width(320)
      visit "/fr/holding-periods"

      expect(page).to have_css("tbody tr", count: 8)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("document.querySelector('tbody td').getBoundingClientRect().right")).to be <= 320
      expect(page.evaluate_script(<<~JS)).to eq(0)
        (() => {
          const frame = document.querySelector(".period-table-container")
          frame.scrollLeft = frame.scrollWidth
          return frame.querySelector("tbody th").getBoundingClientRect().left - frame.getBoundingClientRect().left
        })()
      JS
    end
  end
end
