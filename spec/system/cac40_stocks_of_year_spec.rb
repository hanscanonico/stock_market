# frozen_string_literal: true

require "rails_helper"

RSpec.describe "CAC 40 stocks of a finished year" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { [Date.new(2024, 12, 31), Date.new(2025, 1, 31), Date.new(2025, 12, 31), Date.new(2026, 1, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    stock_closing("GLE.PA", "Société Générale S.A.", 100.0, 120.0, 261.8, 270.0, 280.0)
    stock_closing("RI.PA", "Pernod Ricard S.A.", 100.0, 101.0, 70.8, 72.0, 60.0)
    stock_closing("OR.PA", "L'Oréal S.A.", 100.0, 90.0, 115.6, 110.0, 115.6)
  end

  def stock_closing(symbol, name, *closes)
    seed_asset_values(create(:stock, symbol: symbol, name: name, currency: "EUR"), sessions) { |_date, i| { close: closes[i] } }
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  it "opens from the page of the CAC 40 stocks, then leads to a month and back", :aggregate_failures do
    seed_asset_values(create(:index, symbol: "^FCHI"), sessions) { |_date, i| { close: [7000.0, 7000.0, 7728.0, 8000.0, 8000.0][i] } }
    seed_asset_values(create(:etf, symbol: "CAC.PA", currency: "EUR"), sessions) { |_date, i| { close: [60.0, 60.0, 68.4, 80.0, 80.0][i] } }
    visit cac40_stocks_path
    within("p", text: "Other periods:") { click_link "2025" }

    expect(page).to have_css("h1", text: "CAC 40 stocks in 2025", exact_text: true)
    expect(page).to have_text("From the close of Dec 31, 2024 to the close of Dec 31, 2025, dividends included.")
    expect(page).to have_text("2 of 3 stocks rose. Median return: +15.6%. The index itself: +10.4%. A fund that tracks it, dividends included: +14.0%.")
    expect(page).to have_css("th", text: "2025", exact_text: true)
    expect(table_rows).to eq(["Société Générale S.A. GLE.PA +161.8% +7.0%", "L'Oréal S.A. OR.PA +15.6% 0.0%", "Pernod Ricard S.A. RI.PA −29.2% −15.3%"])
    expect(page).to have_text("Some may not have been in it at the time.")
    expect(page).to have_text("after its fees, and its closing price can stray a little from the index's.")
    expect(page).to have_no_link("2025", exact: true)

    within("nav[aria-labelledby=months]") { all(:link, "January").last.click }
    expect(page).to have_css("h1", text: "CAC 40 stocks in January 2025")
    click_link "2025", exact: true
    expect(page).to have_current_path("/cac-40-stocks/2025")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/cac-40-stocks/2025"

    expect(page).to have_title(/\APalmarès du CAC 40 en 2025\u00a0: meilleures et pires actions/)
    expect(page).to have_css("h1", text: "Les actions du CAC 40 en 2025", exact_text: true)
    expect(page).to have_link("Société Générale S.A.", href: "/fr/instruments/GLE.PA")
    expect(page).to have_link("Janvier", href: "/fr/cac-40-stocks/2025/01")
  end

  it "opens a year once its last session has closed", :aggregate_failures do
    visit "/cac-40-stocks/2026"
    expect(page).to have_current_path("/cac-40-stocks")

    travel_to(Time.utc(2027, 1, 1, 3))
    visit "/cac-40-stocks/2026"
    expect(page).to have_current_path("/cac-40-stocks")

    travel_to(Time.utc(2027, 1, 1, 9))
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2026, 12, 31)]) { { close: 130.9 } } }
    visit "/cac-40-stocks/2026"
    expect(table_rows).to eq(["Pernod Ricard S.A. RI.PA +84.9%", "L'Oréal S.A. OR.PA +13.2%", "Société Générale S.A. GLE.PA −50.0%"])
    expect(page).to have_link("2025", href: "/cac-40-stocks/2025", exact: true)
    visit "/cac-40-stocks/2027"
    expect(page).to have_current_path("/cac-40-stocks")
  end

  it "has no page for a year before 2025, to come, or that doesn't exist", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("OR.PA"), [Date.new(2023, 12, 29)]) { { close: 95.0 } }

    %w[2024 2027 0000 25].each do |year|
      visit "/cac-40-stocks/#{year}"

      expect(page).to have_http_status(:not_found), year
    end
  end
end
