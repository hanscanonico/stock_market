# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Largest ETFs of a finished month" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { [Date.new(2024, 11, 29), Date.new(2024, 12, 31), Date.new(2025, 1, 31), Date.new(2026, 10, 30), Date.new(2026, 11, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    fund_closing("VOO", "Vanguard S&P 500 ETF", 90.0, 90.0, 95.0, 100.0, 97.0, 99.0)
    fund_closing("XLK", "Technology Select Sector SPDR Fund", 90.0, 90.0, 95.0, 100.0, 107.3, 100.0)
    fund_closing("TLT", "iShares 20+ Year Treasury Bond ETF", 90.0, 90.0, 95.0, 100.0, 93.8, 96.0)
  end

  def fund_closing(symbol, name, *closes, type: :etf)
    seed_asset_values(create(type, symbol: symbol, name: name), sessions) { |_date, i| { close: closes[i] } }
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  it "opens from the page of the largest funds, then leads to another month and back", :aggregate_failures do
    fund_closing("^SP500TR", "S&P 500 with dividends reinvested", 90.0, 90.0, 95.0, 100.0, 96.96, 99.0, type: :index)
    visit largest_etfs_path
    click_link "November", match: :first

    expect(page).to have_css("h1", text: "The 100 largest US ETFs in November 2026")
    expect(page).to have_text("From the close of Oct 30, 2026 to the close of Nov 30, 2026, dividends included.")
    expect(page).to have_text("1 of 3 funds beat the S&P 500, whose return was −3.0%. Median return of the funds: −3.0%.")
    expect(table_rows).to eq(["Technology Select Sector SPDR Fund (XLK) +7.3% −6.8%", "Vanguard S&P 500 ETF (VOO) −3.0% +2.1%",
                              "iShares 20+ Year Treasury Bond ETF (TLT) −6.2% +2.3%"])
    expect(page).to have_text("the change from the close of Nov 30, 2026 to the close of Dec 21, 2026")
    expect(page).to have_text("97 funds are left out, for lack of a price at every session.")

    within("nav[aria-labelledby=months]") { all(:link, "January").last.click }
    expect(page).to have_css("h1", text: "The 100 largest US ETFs in January 2025")
    expect(table_rows.last).to eq("Technology Select Sector SPDR Fund (XLK) +5.6% +5.3%")

    click_link "← The largest ETFs now"
    expect(page).to have_current_path("/largest-etfs")
  end

  it "reads in French, without the index while its prices are missing", :aggregate_failures do
    visit "/fr/largest-etfs/2026/11"

    expect(page).to have_title(/\AMeilleurs et pires ETF en novembre 2026\u00a0: les 100 plus grands/)
    expect(page).to have_css("h1", text: "Les 100 plus grands ETF américains en novembre 2026")
    expect(page).to have_text("Performance médiane des fonds : −3,0 %.").and have_no_text("ont battu")
    expect(page).to have_link(href: "/fr/articles/qu-est-ce-qu-un-etf")
    expect(page.html).to include("Performance médiane des fonds\u00a0:", "Depuis\u00a0:")
    expect(page).to have_link("Octobre", href: "/fr/largest-etfs/2026/10")
    expect(page).to have_link("Vanguard S&P 500 ETF (VOO)", href: "/fr/instruments/VOO")
    expect(page).to have_link("← Les plus grands ETF aujourd'hui", href: "/fr/largest-etfs")
  end

  it "says in words that no fund beat the index, in French" do
    fund_closing("^SP500TR", "S&P 500 with dividends reinvested", 90.0, 90.0, 95.0, 100.0, 96.96, 99.0, type: :index)
    visit "/fr/largest-etfs/2025/01"

    expect(page).to have_text("Aucun des 3 fonds n'a battu le S&P 500, dont la performance a été de")
  end

  it "says nothing of funds left out on a month that has them all" do
    stub_const("LargestUsEtfs::SYMBOLS", %w[VOO XLK TLT])
    visit "/largest-etfs/2026/11"

    expect(page).to have_css("tbody tr", count: 3).and have_no_text("left out")
  end

  it "sends the running month to the page of the running year" do
    visit "/largest-etfs/2026/12"

    expect(page).to have_current_path("/largest-etfs")
  end

  it "has no page for a month before 2025, to come, or that doesn't exist", :aggregate_failures do
    %w[2024/12 2027/01 2026/13 2026/00 2025/1 2025/06].each do |month|
      visit "/largest-etfs/#{month}"

      expect(page).to have_http_status(:not_found), month
    end
  end

  context "with a phone", :js do
    before { driven_by(:selenium_chrome_headless) }

    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows every figure without scrolling sideways", :aggregate_failures do
      emulate_width(320)
      visit "/fr/largest-etfs/2026/11"

      expect(page).to have_css("tbody .asset-table-change", count: 6)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.assets-table-container'))")).to eq(0)
    end
  end
end
