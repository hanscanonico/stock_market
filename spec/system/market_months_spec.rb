# frozen_string_literal: true

require "rails_helper"

RSpec.describe "How markets did in a month" do
  include ActiveSupport::Testing::TimeHelpers

  let(:dates) { [Date.new(2025, 12, 31), Date.new(2026, 9, 30), Date.new(2026, 10, 30), Date.new(2026, 11, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 22, 4))
    seed(:stock, "KO", 70.0, 80.0, 80.0, 82.0, 81.0)
    seed(:index, "^SP500TR", 100.0, 110.0, 107.0, 103.8, 108.0)
    seed(:etf, "AGG", 100.0, 100.0, 99.0, 99.9, 99.5)
    seed(:commodity, "GC=F", 4000.0, 3800.0, 3600.0, 3700.0, 3579.5)
    seed(:interest_rate, "^TNX", 4.16, 4.8, 5.1, 4.9, 5.01)
    seed(:crypto, "BTC-USD", 87_000.0, 70_000.0, 60_000.0, 45_000.0, 46_100.0)
  end

  def seed(factory, symbol, *closes)
    seed_asset_values(create(factory, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
  end

  it "opens from the page of the year, then leads to the month before and to the stocks of the month", :aggregate_failures do
    visit "/markets/2026"
    click_link "November"

    expect(page).to have_css("h1", text: "How markets did in November 2026")
    expect(page).to have_text("From the close of Oct 30, 2026 to the close of Nov 30, 2026.")
    expect(page).to have_text("The S&P 500 returned −3.0% with dividends, US bonds +0.9%, gold +2.8% and bitcoin −25.0%.")
    within("#yields") { expect(page).to have_css("tr", text: /10 years\s+\^TNX\s+4\.90%\s+▼ −0\.20 pts/) }
    expect(page).to have_css("[aria-current=page]", text: "November")

    click_link "October"
    expect(page).to have_css("h1", text: "How markets did in October 2026")
    click_link "Best and worst performing stocks of October 2026"
    expect(page).to have_current_path("/best-performing-stocks/2026/10")
    click_link "How markets did in October 2026"
    expect(page).to have_current_path("/markets/2026/10")
    click_link "← Markets in 2026"
    expect(page).to have_current_path("/markets/2026")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/markets/2026/10"

    expect(page).to have_title(/\APerformance des marchés en octobre 2026/)
    expect(page).to have_css("h1", text: "Les marchés en octobre 2026")
    expect(page).to have_link("Novembre", href: "/fr/markets/2026/11")
  end

  it "has no link to the stocks of a month they aren't ranked for", :aggregate_failures do
    [Date.new(2019, 12, 31), Date.new(2020, 1, 31)].each do |date|
      seed_asset_values(Asset.find_by_symbol("^SP500TR"), [date]) { { close: 60.0 } }
    end
    visit "/markets/2020/01"

    expect(page).to have_css("h1", text: "How markets did in January 2020")
    expect(page).to have_no_link(text: "Best and worst performing stocks")
  end

  it "follows the prices in the running month", :aggregate_failures do
    visit "/markets/2026"
    click_link "December"

    expect(page).to have_title(/\AMarket Performance December 2026/)
    expect(page).to have_css("h1", text: "How markets have done in December 2026 so far")
    expect(page).to have_css("meta[name=description][content$='have moved since the end of November 2026.']", visible: :hidden)
    expect(page).to have_text("From the close of Nov 30, 2026. Prices follow the markets while they are open.")
    expect(page).to have_text("The S&P 500 returned +4.0% with dividends, US bonds −0.4%, gold −3.3% and bitcoin +2.4%.")
    expect(page).to have_no_link(text: "Best and worst performing stocks of")
  end

  it "sends a month without a session yet to the page of the running year" do
    travel_to(Time.utc(2027, 1, 1, 9))
    visit "/markets/2027/01"

    expect(page).to have_current_path("/markets/2026")
  end

  it "has no page for other months", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("^SP500TR"), [Date.new(2018, 11, 30), Date.new(2018, 12, 31), Date.new(2019, 1, 31)]) { { close: 50.0 } }

    %w[2018/12 2027/01 2026/13 2019/1 2020/03].each do |month|
      visit "/markets/#{month}"

      expect(page).to have_http_status(:not_found), month
    end
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
    end

    after { clear_emulated_width }

    it "shows every column whole", :aggregate_failures do
      %w[/markets/2026/11 /fr/markets/2026/11].each do |path|
        emulate_width(320)
        visit path

        expect(page).to have_css("#crypto .asset-table-change", text: "25")
        expect(page.evaluate_script("[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0))
      end
    end
  end
end
