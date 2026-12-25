# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Best and worst stocks of a finished quarter" do
  include ActiveSupport::Testing::TimeHelpers

  let(:dates) { [Date.new(2025, 12, 31), Date.new(2026, 3, 31), Date.new(2026, 6, 30), Date.new(2026, 7, 31), Date.new(2026, 9, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 22, 4))
    stock_closing("APP", "AppLovin Corporation", 300.0, 420.0, 400.0, 500.0, 716.0, 680.2)
    stock_closing("SNDK", "Sandisk Corporation", 100.0, 90.0, 150.0, 140.0, 93.6, 86.3)
    stock_closing("KO", "Coca-Cola", 70.0, 77.0, 80.0, 79.0, 82.0, 82.0)
  end

  def stock_closing(symbol, name, *closes)
    seed_asset_values(create(:stock, symbol: symbol, name: name), dates) { |_date, i| { close: closes[i] } }
  end

  it "opens from the page of the running year, then leads to another quarter and to a month", :aggregate_failures do
    visit performers_path
    click_link "Q3 2026"

    expect(page).to have_css("h1", text: "Best and worst performing US stocks of Q3 2026")
    expect(page).to have_text("From the close of Jun 30, 2026 to the close of Sep 30, 2026")
    expect(page).to have_text("3 stocks compared: 2 rose, and the median return was +2.5%.")
    expect(page).to have_css("tr", text: /APP\s+AppLovin Corporation.*\+79\.0%.*−5\.0%/m)
    expect(page).to have_css("tr", text: /SNDK.*−37\.6%.*−7\.8%/m)
    expect(page).to have_css("th", text: "Q3 2026", count: 2)
    expect(page).to have_text("that closed Q3 2026 at $1 or more")
    expect(page).to have_css("[aria-current=page]", text: "Q3 2026", count: 1)

    click_link "Q1 2026"
    expect(page).to have_css("tr", text: /APP.*\+40\.0%.*\+62\.0%/m)
    within("nav[aria-labelledby=months]") { click_link "July", match: :first }
    expect(page).to have_css("h1", text: "Best and worst performing US stocks of July 2026")
    expect(page).to have_link("Q2 2026", href: "/best-performing-stocks/2026/q2")
  end

  it "is listed under its year", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 1, 12))
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2026, 12, 31)]) { { close: 90.0 } } }
    visit "/best-performing-stocks/2026"

    expect(page).to have_link("Q4 2026", href: "/best-performing-stocks/2026/q4")
    expect(page).to have_no_link("Q4 2025")
  end

  it "gives a year no line of quarters before its first one ends", :aggregate_failures do
    travel_to(Time.utc(2027, 2, 2, 9))
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2026, 12, 31), Date.new(2027, 1, 29)]) { { close: 90.0 } } }
    visit performers_path

    within("nav[aria-labelledby=months]") do
      expect(page).to have_text("2027 January 2026 January February", normalize_ws: true)
      expect(page).to have_text("December Quarters Q1 2026 Q2 2026 Q3 2026 Q4 2026", normalize_ws: true)
    end
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/best-performing-stocks/2026/q1"

    expect(page).to have_title(/\ALes 20 meilleures actions américaines au 1er trimestre 2026, et les 20 pires/)
    expect(page).to have_css("h1", text: "Meilleures et pires performances des actions américaines au 1er trimestre 2026")
    expect(page).to have_css("th", text: "T1 2026", count: 2)
    expect(page).to have_link("Les marchés au 1er trimestre 2026", href: "/fr/markets/2026/q1")
  end

  it "sends the running quarter to the page of the running year" do
    visit "/best-performing-stocks/2026/q4"

    expect(page).to have_current_path("/best-performing-stocks")
  end

  it "has no page for other quarters", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("KO"), [Date.new(2024, 9, 30), Date.new(2024, 12, 31), Date.new(2025, 3, 31)]) { { close: 60.0 } }

    %w[2024/q4 2027/q1 2026/q0 2026/q5 2026/Q3 2025/1].each do |quarter|
      visit "/best-performing-stocks/#{quarter}"

      expect(page).to have_http_status(:not_found), quarter
    end
  end

  context "with a phone", :js do
    before { driven_by(:selenium_chrome_headless) }

    after { clear_emulated_width }

    it "shows every column whole", :aggregate_failures do
      stock_closing("GOOGL", "Charles River Laboratories International Inc.", 100.0, 100.0, 100.0, 100.0, 1234.6, 15_000.0)
      { "/best-performing-stocks/2026/q3" => "+1,134.6%",
        "/fr/best-performing-stocks/2026/q3" => "+1\u202F134,6 %" }.each do |path, rise|
        emulate_width(320)
        visit path

        expect(page).to have_css(".asset-table-return", text: rise)
        expect(page.evaluate_script("[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0))
      end
    end
  end
end
