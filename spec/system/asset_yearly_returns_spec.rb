# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The return of each year on the page of an asset" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to Time.zone.local(2026, 6, 16, 12)
    days = [2022, 2023, 2024, 2025].map { |year| Date.new(year, 12, 30) } << Date.new(2026, 6, 15)
    seed_asset_values(stock, days) { |_, i| { close: [10, 12, 9, 18, 20][i] } }
    stock.update!(current_price: 20, current_price_date: Date.new(2026, 6, 15))
  end

  let(:stock) { create(:stock, symbol: "KO", name: "Coca-Cola") }

  context "without a browser" do
    before { driven_by(:rack_test) }

    it "says how often the year was up, its best and its worst", :aggregate_failures do
      visit "/instruments/KO"

      within("section.asset-years") do
        expect(page).to have_css("h2", text: "KO returns by year")
        expect(page).to have_text("Up in 2 of 3 full years. Best: 2025 (+100.0%). Worst: 2024 (−25.0%).")
        expect(page).to have_text("dividends included, through June 15, 2026. Prices in USD.")
      end
    end

    it "mentions neither dividends nor a currency for an index", :aggregate_failures do
      index = create(:index, symbol: "^GSPC", current_price: 20, current_price_date: Date.new(2026, 6, 15))
      stock.asset_values.update_all(asset_id: index.id)
      visit "/instruments/%5EGSPC"

      expect(page).to have_css(".asset-years p", text: "one year-end close to the next, through June 15, 2026. On this scale")
    end

    it "ends with the last full year of a company bought for cash" do
      stock.update!(symbol: "AES", current_price_date: Date.new(2026, 3, 2))
      visit "/instruments/AES"

      expect(page).to have_css(".asset-years p", text: "dividends included, through December 31, 2025.")
    end

    it "speaks French" do
      visit "/fr/instruments/KO"

      expect(page).to have_css("h2", text: "KO : performance année par année")
        .and have_text("dividendes compris, jusqu'au 15 juin 2026.")
    end
  end

  it "opens the figure of every year, the newest first", :js do
    visit "/instruments/KO"
    within("section.asset-years") do
      expect(page).to have_no_css(".article-year")
      find("summary", text: "Every year's return").click

      expect(all(".article-year", count: 4).map { |year| year.text(normalize_ws: true) })
        .to eq(["2026 (YTD) +11.1%", "2025 +100.0%", "2024 −25.0%", "2023 +20.0%"])
    end
  end
end
