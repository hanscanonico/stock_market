# frozen_string_literal: true

require "rails_helper"

RSpec.describe "CAC 40 stocks of a finished quarter" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { [Date.new(2024, 9, 30), Date.new(2024, 12, 31), Date.new(2025, 3, 31), Date.new(2026, 6, 30), Date.new(2026, 7, 31), Date.new(2026, 9, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    stock_closing("SAN.PA", "Sanofi S.A.", 90.0, 100.0, 104.0, 80.0, 70.0, 98.24, 97.2)
    stock_closing("STLAP.PA", "Stellantis N.V.", 90.0, 100.0, 80.0, 12.0, 14.0, 9.9, 7.8)
    stock_closing("OR.PA", "L'Oréal S.A.", 90.0, 100.0, 100.0, 50.0, 55.0, 50.0, 55.0)
  end

  def stock_closing(symbol, name, *closes)
    seed_asset_values(create(:stock, symbol: symbol, name: name, currency: "EUR"), sessions) { |_date, i| { close: closes[i] } }
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  it "opens from the page of the CAC 40 stocks, then leads to another quarter, to a month and back", :aggregate_failures do
    seed_asset_values(create(:index, symbol: "^FCHI"), sessions) { |_date, i| { close: [7000.0, 7000.0, 7000.0, 8000.0, 8000.0, 7576.0, 8000.0][i] } }
    seed_asset_values(create(:etf, symbol: "CAC.PA", currency: "EUR"), sessions) { |_date, i| { close: [60.0, 60.0, 60.0, 80.0, 80.0, 76.08, 80.0][i] } }
    visit cac40_stocks_path
    click_link "Q3 2026"

    expect(page).to have_css("h1", text: "CAC 40 stocks in Q3 2026", exact_text: true)
    expect(page).to have_text("From the close of Jun 30, 2026 to the close of Sep 30, 2026, dividends included.")
    expect(page).to have_text("1 of 3 stocks rose. Median return: 0.0%. The index itself: −5.3%. A fund that tracks it, dividends included: −4.9%.")
    expect(page).to have_css("th", text: "Q3 2026", exact_text: true)
    expect(table_rows).to eq(["Sanofi S.A. SAN.PA +22.8% −1.1%", "L'Oréal S.A. OR.PA 0.0% +10.0%", "Stellantis N.V. STLAP.PA −17.5% −21.2%"])
    expect(page).to have_css("[aria-current=page]", text: "Q3 2026", count: 1)
    expect(page).to have_text("Quarters Q1 2026 Q2 2026 Q3 2026")

    click_link "Q1 2025"
    expect(table_rows.first).to eq("Sanofi S.A. SAN.PA +4.0% −6.5%")
    within("nav[aria-labelledby=months]") { click_link "July", match: :first }
    expect(page).to have_css("h1", text: "CAC 40 stocks in July 2026")
    click_link "Q3 2026"
    click_link "← CAC 40 stocks now"
    expect(page).to have_current_path("/cac-40-stocks")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/cac-40-stocks/2026/q3"

    expect(page).to have_title(/\APalmarès du CAC 40 au 3e trimestre 2026\u00a0: meilleures et pires actions/)
    expect(page).to have_css("h1", text: "Les actions du CAC 40 au 3e trimestre 2026", exact_text: true)
    expect(page).to have_css("th", text: "T3 2026", exact_text: true)
    expect(page).to have_link("T1 2025", href: "/fr/cac-40-stocks/2025/q1")
  end

  it "opens a quarter once its last session has closed", :aggregate_failures do
    visit "/cac-40-stocks/2026/q4"
    expect(page).to have_current_path("/cac-40-stocks")

    travel_to(Time.utc(2027, 1, 1, 9))
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2026, 12, 31)]) { { close: 60.0 } } }
    visit "/cac-40-stocks/2026/q4"
    expect(table_rows).to eq(["Stellantis N.V. STLAP.PA +506.1%", "L'Oréal S.A. OR.PA +20.0%", "Sanofi S.A. SAN.PA −38.9%"])
  end

  it "has no page for a quarter before 2025, to come, or that doesn't exist", :aggregate_failures do
    %w[2024/q4 2027/q1 2026/q0 2026/q5 2026/Q3].each do |quarter|
      visit "/cac-40-stocks/#{quarter}"

      expect(page).to have_http_status(:not_found), quarter
    end
  end
end
