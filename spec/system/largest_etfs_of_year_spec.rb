# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Largest ETFs of a finished year" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { [Date.new(2024, 12, 31), Date.new(2025, 1, 31), Date.new(2025, 12, 31), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    closing(:etf, "VOO", "Vanguard S&P 500 ETF", 100.0, 103.0, 117.8, 127.3)
    closing(:etf, "GLDM", "SPDR Gold MiniShares Trust", 100.0, 107.0, 164.2, 130.0)
    closing(:etf, "IBIT", "iShares Bitcoin Trust ETF", 100.0, 109.0, 93.6, 50.0)
    closing(:index, "^SP500TR", "S&P 500 with dividends reinvested", 100.0, 103.0, 117.9, 127.5)
  end

  def closing(type, symbol, name, *closes)
    seed_asset_values(create(type, symbol: symbol, name: name), sessions) { |_date, i| { close: closes[i] } }
  end

  it "opens from the page of the largest funds, then leads to a month and back", :aggregate_failures do
    visit largest_etfs_path
    within("p", text: "Other periods:") { click_link "2025" }

    expect(page).to have_css("h1", text: "The 100 largest US ETFs in 2025", exact_text: true)
    expect(page).to have_text("1 of 3 funds beat the S&P 500, whose return was +17.9%. Median return of the funds: +17.8%.")
    expect(all("tbody tr").map { |row| row.text.squish })
      .to eq(["GLDM SPDR Gold MiniShares Trust +64.2% −20.8%", "VOO Vanguard S&P 500 ETF +17.8% +8.1%", "IBIT iShares Bitcoin Trust ETF −6.4% −46.6%"])
    expect(page).to have_no_link("2025", exact: true)

    within("nav[aria-labelledby=months]") { all(:link, "January").last.click }
    expect(page).to have_css("h1", text: "The 100 largest US ETFs in January 2025")
    click_link "2025", exact: true
    expect(page).to have_current_path("/largest-etfs/2025")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/largest-etfs/2025"

    expect(page).to have_title(/\AMeilleurs et pires ETF en 2025\u00a0: les 100 plus grands/)
    expect(page).to have_css("h1", text: "Les 100 plus grands ETF américains en 2025", exact_text: true)
    expect(page).to have_link("Janvier", href: "/fr/largest-etfs/2025/01")
  end

  it "sends the running year to the page of the running year" do
    visit "/largest-etfs/2026"

    expect(page).to have_current_path("/largest-etfs")
  end

  it "has no page for a year before 2025 or to come", :aggregate_failures do
    %w[2024 2027].each do |year|
      visit "/largest-etfs/#{year}"

      expect(page).to have_http_status(:not_found), year
    end
  end

  context "with a phone", :js do
    before { driven_by(:selenium_chrome_headless) }

    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows every figure without scrolling sideways", :aggregate_failures do
      emulate_width(320)
      visit "/fr/largest-etfs/2025"

      expect(page).to have_css("tbody .asset-table-return", count: 6)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.assets-table-container'))")).to eq(0)
    end
  end
end
