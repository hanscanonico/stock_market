# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Best and worst stocks of a finished year" do
  include ActiveSupport::Testing::TimeHelpers

  let(:dates) { [Date.new(2024, 12, 31), Date.new(2025, 12, 31), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 22, 4))
    stock_closing("PL", "Planet Labs PBC", 4.04, 19.72, 14.14)
    stock_closing("TTD", "The Trade Desk Inc.", 117.53, 37.96, 15.3)
    stock_closing("KO", "Coca-Cola", 100.0, 108.5, 120.0)
  end

  def stock_closing(symbol, name, *closes)
    seed_asset_values(create(:stock, symbol: symbol, name: name), dates.first(closes.size)) { |_date, i| { close: closes[i] } }
  end

  it "opens from the page of the running year", :aggregate_failures do
    visit performers_path
    click_link "Best and worst performing stocks of 2025, the full year"

    expect(page).to have_css("h1", text: "Best and worst performing US stocks of 2025")
    expect(page).to have_text("From the close of Dec 31, 2024 to the close of Dec 31, 2025")
    expect(page).to have_text("3 stocks compared: 2 rose, and the median return was +8.5%.")
    expect(page).to have_css("tr", text: /PL\s+Planet Labs PBC.*\+388\.1%.*−28\.3%/m)
    expect(page).to have_css("tr", text: /TTD.*−67\.7%.*−59\.7%/m)
    expect(page).to have_text("the change from the close of Dec 31, 2025 to the close of Dec 21, 2026")
    expect(page).to have_text("They are not a forecast.")
  end

  it "leaves a dash for a stock that stopped trading after that year" do
    stock_closing("WBD", "Warner Bros. Discovery Inc.", 10.57, 28.82)
    visit "/best-performing-stocks/2025"

    expect(page).to have_css("tr", text: /WBD\s+Warner Bros\. Discovery Inc\..*\+172\.7%\s+—\z/m)
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/best-performing-stocks/2025"

    expect(page).to have_css("h1", text: "Meilleures et pires performances des actions américaines en 2025")
    expect(page).to have_text("3 actions comparées : 2 ont monté")
  end

  it "sends the running year to the page that ranks it" do
    visit "/best-performing-stocks/2026"

    expect(page).to have_current_path("/best-performing-stocks")
  end

  it "waits on January 1 until most stocks have the last close of the year", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 1, 6))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2027, 1, 1, 4))
    stocks = Asset.where(symbol: %w[PL TTD KO]).order(:symbol).to_a
    last_close = ->(stock) { seed_asset_values(stock, [Date.new(2026, 12, 31)]) { { close: 120.0 } } }
    last_close.call(stocks.first)
    visit "/best-performing-stocks/2026"
    expect(page).to have_current_path("/best-performing-stocks")

    stocks.drop(1).each(&last_close)
    visit "/best-performing-stocks/2026"
    expect(page).to have_css("h1", text: "Best and worst performing US stocks of 2026")
    expect(page).to have_text("3 stocks compared")
    expect(page).to have_no_text("Since")
  end

  it "has no page for a finished year without the closes it starts from" do
    Assets::Value.where(date: dates.first).delete_all
    visit "/best-performing-stocks/2025"

    expect(page).to have_http_status(:not_found)
  end

  it "has no page for the years before and the years to come", :aggregate_failures do
    seed_asset_values(Asset.find_by!(symbol: "KO"), [Date.new(2023, 12, 29)]) { { close: 90.0 } }
    [2024, 2027].each do |year|
      visit "/best-performing-stocks/#{year}"

      expect(page).to have_http_status(:not_found)
    end
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      stock_closing("GOOGL", "Charles River Laboratories International Inc.", 100.0, 1234.6, 15_000.0)
    end

    after { clear_emulated_width }

    it "shows every column whole", :aggregate_failures do
      [320, 360].each do |width|
        emulate_width(width)
        visit "/fr/best-performing-stocks/2025"

        expect(page).to have_css(".asset-table-return", text: "+1\u202F134,6 %")
        expect(page.evaluate_script("[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0))
      end
    end
  end
end
