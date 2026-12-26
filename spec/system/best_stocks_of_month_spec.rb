# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Best and worst stocks of a finished month" do
  include ActiveSupport::Testing::TimeHelpers

  let(:dates) { [Date.new(2026, 9, 30), Date.new(2026, 10, 30), Date.new(2026, 11, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 22, 4))
    stock_closing("APP", "AppLovin Corporation", 500.0, 400.0, 716.0, 680.2)
    stock_closing("SNDK", "Sandisk Corporation", 100.0, 150.0, 93.6, 86.3)
    stock_closing("KO", "Coca-Cola", 80.0, 80.0, 82.0, 82.0)
  end

  def stock_closing(symbol, name, *closes)
    seed_asset_values(create(:stock, symbol: symbol, name: name), dates.first(closes.size)) { |_date, i| { close: closes[i] } }
  end

  it "opens from the page of the running year, then leads to the month before", :aggregate_failures do
    visit performers_path
    expect(page).to have_link("month by month", href: "#months").and have_css("h2#months")
    within("nav[aria-labelledby=months]") { click_link "November", match: :first }

    expect(page).to have_css("h1", text: "Best and worst performing US stocks of November 2026")
    expect(page).to have_text("From the close of Oct 30, 2026 to the close of Nov 30, 2026")
    expect(page).to have_text("3 stocks compared: 2 rose, and the median return was +2.5%.")
    expect(page).to have_css("tr", text: /APP\s+AppLovin Corporation.*\+79\.0%.*−5\.0%/m)
    expect(page).to have_css("tr", text: /SNDK.*−37\.6%.*−7\.8%/m)
    expect(page).to have_css("th", text: "Nov 2026", count: 2)
    expect(page).to have_css("[aria-current=page]", text: "November")

    click_link "October", match: :first
    expect(page).to have_css("h1", text: "Best and worst performing US stocks of October 2026")
    expect(page).to have_css("tr", text: /SNDK.*\+50\.0%.*−42\.5%/m)
  end

  it "is listed under its year", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 1, 12))
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2025, 12, 31), Date.new(2026, 12, 31)]) { { close: 90.0 } } }
    visit "/best-performing-stocks/2026"

    expect(page).to have_link("December", href: "/best-performing-stocks/2026/12")
    expect(page).to have_css("nav[aria-labelledby=months] a", count: 16)
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/best-performing-stocks/2026/10"

    expect(page).to have_title(/\ALes 20 meilleures actions américaines en octobre 2026, et les 20 pires/)
    expect(page).to have_css("h1", text: "Meilleures et pires performances des actions américaines en octobre 2026")
    expect(page).to have_link("Novembre", href: "/fr/best-performing-stocks/2026/11")
  end

  it "sends the running month to the page that ranks the last 30 days" do
    visit "/best-performing-stocks/2026/12"

    expect(page).to have_current_path("/best-performing-stocks")
  end

  it "has no page for other months", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("KO"), [Date.new(2024, 11, 29), Date.new(2024, 12, 31), Date.new(2025, 1, 31)]) { { close: 60.0 } }

    %w[2024/12 2027/01 2026/13 2026/00 2025/1].each do |month|
      visit "/best-performing-stocks/#{month}"

      expect(page).to have_http_status(:not_found), month
    end
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      stock_closing("GOOGL", "Charles River Laboratories International Inc.", 100.0, 100.0, 1234.6, 15_000.0)
    end

    after { clear_emulated_width }

    it "shows every column whole", :aggregate_failures do
      { "/best-performing-stocks/2026/11" => "+1,134.6%",
        "/fr/best-performing-stocks/2026/11" => "+1\u202F134,6 %" }.each do |path, rise|
        emulate_width(320)
        visit path

        expect(page).to have_css(".asset-table-return", text: rise)
        expect(page.evaluate_script("[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0))
      end
    end
  end
end
