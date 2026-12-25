# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Returns by holding period" do
  before { with_month_ends(create(:index, symbol: "^SP500TR"), Date.new(2004, 1)..Date.new(2016, 2)) { |i| i == 144 ? 50.0 : 100.0 + i } }

  # The last month is under way.
  def with_month_ends(asset, months)
    dates = months.select { |date| date.day == 1 }.map(&:end_of_month)
    dates[-1] = dates.last.change(day: 15)
    seed_asset_values(asset, dates) { |_date, i| { open: yield(i), close: yield(i) } }
  end

  def import_fund = with_month_ends(create(:etf, symbol: "CAC.PA"), Date.new(2015, 11)..Date.new(2016, 2)) { 20.0 }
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

    it "puts the CAC 40 first in French", :aggregate_failures do
      import_fund
      visit "/fr/holding-periods"

      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(first("thead").all("th").map { |header| header.text.squish }).to eq(["Durée", "En perte", "Pire par an", "Médiane par an", "Meilleure par an"])
      expect(table_rows.first).to eq("1 an | 30 % 98 sur 325 | −42,6 % | +13,5 % | +90,9 %")
      expect(page).to have_text("24 des 217 périodes de 10 ans ont fini en perte. La pire a commencé fin août 2000 : −3,2 % par an.")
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
