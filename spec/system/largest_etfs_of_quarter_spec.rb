# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Largest ETFs of a finished quarter" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { [Date.new(2024, 9, 30), Date.new(2024, 12, 31), Date.new(2026, 6, 30), Date.new(2026, 7, 31), Date.new(2026, 9, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    closing(:etf, "VOO", "Vanguard S&P 500 ETF", 90.0, 95.0, 100.0, 101.0, 102.3, 99.0)
    closing(:etf, "XLF", "Financial Select Sector SPDR Fund", 90.0, 95.0, 100.0, 96.0, 112.4, 120.0)
    closing(:etf, "TLT", "iShares 20+ Year Treasury Bond ETF", 90.0, 95.0, 100.0, 99.0, 96.8, 95.0)
    closing(:index, "^SP500TR", "S&P 500 with dividends reinvested", 90.0, 95.0, 100.0, 101.0, 102.3, 99.0)
  end

  def closing(type, symbol, name, *closes)
    seed_asset_values(create(type, symbol: symbol, name: name), sessions) { |_date, i| { close: closes[i] } }
  end

  it "opens from the page of the largest funds, then leads to a month and back", :aggregate_failures do
    visit largest_etfs_path
    click_link "Q3 2026"

    expect(page).to have_css("h1", text: "The 100 largest US ETFs in Q3 2026", exact_text: true)
    expect(page).to have_text("1 of 3 funds beat the S&P 500, whose return was +2.3%. Median return of the funds: +2.3%.")
    expect(all("tbody tr").map { |row| row.text.squish })
      .to eq(["Financial Select Sector SPDR Fund (XLF) +12.4% +6.8%", "Vanguard S&P 500 ETF (VOO) +2.3% −3.2%", "iShares 20+ Year Treasury Bond ETF (TLT) −3.2% −1.9%"])
    expect(page).to have_css("[aria-current=page]", text: "Q3 2026", count: 1)

    within("nav[aria-labelledby=months]") { click_link "July", match: :first }
    expect(page).to have_css("h1", text: "The 100 largest US ETFs in July 2026")
    click_link "Q3 2026"
    expect(page).to have_current_path("/largest-etfs/2026/q3")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/largest-etfs/2026/q3"

    expect(page).to have_title(/\AMeilleurs et pires ETF au 3e trimestre 2026\u00a0: les 100 plus grands/)
    expect(page).to have_css("h1", text: "Les 100 plus grands ETF américains au 3e trimestre 2026", exact_text: true)
    expect(page).to have_css("th", text: "T3 2026", exact_text: true)
  end

  it "sends the running quarter to the page of the running year" do
    visit "/largest-etfs/2026/q4"

    expect(page).to have_current_path("/largest-etfs")
  end

  it "has no page for a quarter before 2025, to come, or that doesn't exist", :aggregate_failures do
    %w[2024/q4 2027/q1 2026/q0 2026/q5 2026/Q3].each do |quarter|
      visit "/largest-etfs/#{quarter}"

      expect(page).to have_http_status(:not_found), quarter
    end
  end

  context "with a phone", :js do
    before { driven_by(:selenium_chrome_headless) }

    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows every figure without scrolling sideways", :aggregate_failures do
      emulate_width(320)
      visit "/fr/largest-etfs/2026/q3"

      expect(page).to have_css("tbody .asset-table-change", count: 6)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.assets-table-container'))")).to eq(0)
    end
  end
end
