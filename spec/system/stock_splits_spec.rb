# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock splits" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Time.zone.local(2026, 12, 19, 12))
  end

  def stock_split(symbol, date, ratio, price_now: 110)
    stock = create(:stock, symbol: symbol, name: "#{symbol} Inc.")
    create(:stock_value, asset: stock, date: date - 1, close: 100)
    create(:stock_value, asset: stock, date: date, close: 100, stock_splits: ratio)
    stock.update!(current_price: price_now, current_price_date: Date.new(2026, 12, 18))
  end

  context "with splits in two of the three years" do
    before do
      stock_split("KLAC", Date.new(2026, 6, 12), 10)
      stock_split("AMCR", Date.new(2026, 1, 15), 0.2)
      stock_split("NVDA", Date.new(2024, 6, 10), 10)
    end

    it "opens from the footer and lists them by year", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Stock splits" }

      expect(page).to have_current_path(stock_splits_path)
      expect(page).to have_css("h1", text: "Stock splits, 2024 to 2026").and have_text("None of the stocks we follow has split in 2025.")
      expect(page).to have_css(".list-notes", text: "In a 1-for-5 reverse split, five shares become one")
      expect(all("main h2").map(&:text)).to eq(%w[2026 2025 2024])
      expect(all("tbody tr").map { |row| row.text.squish }).to match(
        [/KLAC KLAC Inc\. 10-for-1 Jun 12 ▲ \+10\.0%/, /AMCR AMCR Inc\. 1-for-5 \(reverse\) Jan 15/, /NVDA NVDA Inc\. 10-for-1 Jun 10/]
      )
    end

    it "leads to a stock's chart" do
      visit stock_splits_path
      click_link "KLAC"

      expect(page).to have_current_path(instrument_path("KLAC"))
    end

    it "reads in French" do
      visit "/fr/stock-splits"

      expect(page).to have_css("h1", text: "Divisions d'actions (stock splits), de 2024 à 2026")
        .and have_css("tbody tr", text: /AMCR.*1 pour 5 \(regroupement\)\s+15 janv\./m)
    end
  end

  it "gives a change that rounds to zero no sign, arrow or colour" do
    stock_split("FLAT", Date.new(2026, 6, 12), 10, price_now: 100)
    stock_split("DOWN", Date.new(2026, 5, 12), 10, price_now: 99.97)
    visit stock_splits_path

    expect(all("td.asset-table-change .unchanged").map { |change| change.text.squish }).to eq(["0.0%", "0.0%"])
  end

  it "says so before the first prices" do
    visit stock_splits_path

    expect(page).to have_text("No closing prices yet.").and have_no_css("table")
  end
end
