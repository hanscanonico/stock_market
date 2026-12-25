# frozen_string_literal: true

require "rails_helper"

RSpec.describe "CAC 40 stocks of a finished month" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { [Date.new(2024, 12, 31), Date.new(2025, 1, 31), Date.new(2026, 9, 30), Date.new(2026, 10, 30), Date.new(2026, 11, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    stock_closing("SAN.PA", "Sanofi S.A.", 100.0, 90.0, 80.0, 80.0, 98.24, 97.2)
    stock_closing("STLAP.PA", "Stellantis N.V.", 100.0, 100.0, 10.0, 12.0, 9.9, 7.8)
    stock_closing("OR.PA", "L'Oréal S.A.", 100.0, 100.0, 50.0, 50.0, 50.0, 55.0)
  end

  def stock_closing(symbol, name, *closes)
    seed_asset_values(create(:stock, symbol: symbol, name: name, currency: "EUR"), sessions) { |_date, i| { close: closes[i] } }
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  it "opens from the page of the CAC 40 stocks, then leads to another month and back", :aggregate_failures do
    seed_asset_values(create(:index, symbol: "^FCHI"), sessions) { |_date, i| { close: [7000.0, 7000.0, 8000.0, 8000.0, 8184.0, 8000.0][i] } }
    seed_asset_values(create(:etf, symbol: "CAC.PA", currency: "EUR"), sessions) { |_date, i| { close: [60.0, 60.0, 80.0, 80.0, 82.24, 80.0][i] } }
    visit cac40_stocks_path
    click_link "November", match: :first

    expect(page).to have_css("h1", text: "CAC 40 stocks in November 2026")
    expect(page).to have_text("From the close of Oct 30, 2026 to the close of Nov 30, 2026, dividends included.")
    expect(page).to have_text("1 of 3 stocks rose. Median return: 0.0%. The index itself: +2.3%. A fund that tracks it, dividends included: +2.8%.")
    expect(table_rows).to eq(["Sanofi S.A. SAN.PA +22.8% −1.1%", "L'Oréal S.A. OR.PA 0.0% +10.0%", "Stellantis N.V. STLAP.PA −17.5% −21.2%"])
    expect(page).to have_text("the change from the close of Nov 30, 2026 to the close of Dec 21, 2026")
    expect(page).to have_text("37 stocks are left out, for lack of a price at every session.")
    expect(page).to have_css("[aria-current=page]", text: "November")

    click_link "October", match: :first
    expect(page).to have_css("h1", text: "CAC 40 stocks in October 2026")
    expect(table_rows.first).to eq("Stellantis N.V. STLAP.PA +20.0% −35.0%")

    click_link "← CAC 40 stocks now"
    expect(page).to have_current_path("/cac-40-stocks")
  end

  it "reads in French, without the index while the prices of its fund are missing", :aggregate_failures do
    seed_asset_values(create(:index, symbol: "^FCHI"), sessions) { { close: 8000.0 } }
    visit "/fr/cac-40-stocks/2026/11"

    expect(page).to have_title(/\APalmarès du CAC 40 en novembre 2026\u00a0: meilleures et pires actions/)
    expect(page).to have_css("h1", text: "Les actions du CAC 40 en novembre 2026")
    expect(page).to have_text("1 action sur 3 a monté.").and have_text("Ce sont les membres actuels de l'indice")
    expect(page).to have_no_text(/indice lui-même|un fonds qui le suit/)
    expect(page.html).to include("Performance médiane\u00a0:", "Depuis\u00a0:")
    expect(page).to have_link("Octobre", href: "/fr/cac-40-stocks/2026/10")
    expect(page).to have_link("Sanofi S.A.", href: "/fr/instruments/SAN.PA")

    visit "/fr/cac-40-stocks/2025/01"
    expect(page).to have_text("Aucune des 3 actions n'a monté. Performance médiane")
  end

  it "says nothing of the days since, while the month's last session is the newest", :aggregate_failures do
    travel_to(Time.utc(2026, 12, 1, 9))
    Asset.find_each { |stock| stock.update!(current_price_date: sessions[-2]) }
    visit "/cac-40-stocks/2026/11"

    expect(page).to have_css("thead th", count: 2)
    expect(page).to have_no_text("Since")
  end

  it "sends the running month to the page of the running year" do
    visit "/cac-40-stocks/2026/12"

    expect(page).to have_current_path("/cac-40-stocks")
  end

  it "has no page for a month before 2025, to come, or that doesn't exist", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("SAN.PA"), [Date.new(2024, 11, 29)]) { { close: 95.0 } }

    %w[2024/12 2027/01 2026/13 2026/00 2025/1 2025/06].each do |month|
      visit "/cac-40-stocks/#{month}"
      expect(page.status_code).to eq(404), month
    end
  end
end
