# frozen_string_literal: true

require "rails_helper"

RSpec.describe "How markets did in a quarter" do
  include ActiveSupport::Testing::TimeHelpers

  let(:dates) { [Date.new(2025, 12, 31), Date.new(2026, 3, 31), Date.new(2026, 6, 30), Date.new(2026, 7, 31), Date.new(2026, 9, 30), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 22, 4))
    seed(:stock, "KO", 70.0, 75.0, 80.0, 81.0, 82.0, 81.0)
    seed(:index, "^SP500TR", 100.0, 96.0, 110.0, 105.0, 112.5, 108.0)
    seed(:etf, "AGG", 100.0, 100.0, 99.0, 98.0, 97.6, 99.5)
    seed(:commodity, "GC=F", 4000.0, 3800.0, 3600.0, 3700.0, 3733.2, 3579.5)
    seed(:interest_rate, "^TNX", 4.16, 4.3, 4.42, 4.5, 4.62, 5.01)
    seed(:crypto, "BTC-USD", 87_000.0, 70_000.0, 60_000.0, 65_000.0, 85_620.0, 46_100.0)
  end

  def seed(factory, symbol, *closes)
    seed_asset_values(create(factory, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
  end

  it "opens from the page of the year, then leads to another quarter, to a month and to the stocks", :aggregate_failures do
    visit "/markets/2026"
    click_link "Q3 2026"

    expect(page).to have_css("h1", text: "How markets did in Q3 2026")
    expect(page).to have_text("From the close of Jun 30, 2026 to the close of Sep 30, 2026.")
    expect(page).to have_text("The S&P 500 returned +2.3% with dividends, US bonds −1.4%, gold +3.7% and bitcoin +42.7%.")
    within("#yields") { expect(page).to have_css("tr", text: /10 years\s+\^TNX\s+4\.62%\s+▲ \+0\.20 pts/) }
    expect(page).to have_css("[aria-current=page]", text: "Q3 2026", count: 1)

    click_link "Best and worst performing stocks of Q3 2026"
    expect(page).to have_current_path("/best-performing-stocks/2026/q3")
    click_link "How markets did in Q3 2026"
    click_link "Q1 2026"
    expect(page).to have_text("The S&P 500 returned −4.0% with dividends")
    click_link "July"
    expect(page).to have_css("h1", text: "How markets did in July 2026")
    click_link "Q2 2026"
    click_link "← Markets in 2026"
    expect(page).to have_current_path("/markets/2026")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/markets/2026/q3"

    expect(page).to have_title(/\ALes marchés au 3e trimestre 2026/)
    expect(page).to have_css("h1", text: "Les marchés au 3e trimestre 2026")
    expect(page).to have_link("T1 2026", href: "/fr/markets/2026/q1")
    expect(page).to have_link("Meilleures et pires performances au 3e trimestre 2026", href: "/fr/best-performing-stocks/2026/q3")
  end

  it "has no link to the stocks of a quarter they aren't ranked for", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("^SP500TR"), [Date.new(2019, 12, 31), Date.new(2020, 3, 31)]) { { close: 60.0 } }
    visit "/markets/2020/q1"

    expect(page).to have_css("h1", text: "How markets did in Q1 2020")
    expect(page).to have_no_link(text: "Best and worst performing stocks")
  end

  it "follows the prices in the running quarter", :aggregate_failures do
    visit "/markets/2026/q3"
    click_link "Q4 2026"

    expect(page).to have_css("h1", text: "How markets have done in Q4 2026 so far")
    expect(page).to have_css("meta[name=description][content$='have moved since the end of Q3 2026.']", visible: :hidden)
    expect(page).to have_text("From the close of Sep 30, 2026. Prices follow the markets while they are open.")
    expect(page).to have_text("The S&P 500 returned −4.0% with dividends, US bonds +1.9%")
    expect(page).to have_no_link(text: "Best and worst performing stocks of")
  end

  it "sends a quarter without a session yet to the page of the running year" do
    travel_to(Time.utc(2027, 1, 1, 9))
    visit "/markets/2027/q1"

    expect(page).to have_current_path("/markets/2026")
  end

  it "has no page for other quarters", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("^SP500TR"), [Date.new(2018, 9, 28), Date.new(2018, 12, 31), Date.new(2019, 3, 29)]) { { close: 50.0 } }

    %w[2018/q4 2027/q1 2026/q0 2026/q5 2026/Q3 2019/1 2020/q3].each do |quarter|
      visit "/markets/#{quarter}"

      expect(page).to have_http_status(:not_found), quarter
    end
  end

  context "with a phone", :js do
    before { driven_by(:selenium_chrome_headless) }

    after { clear_emulated_width }

    it "shows every column whole", :aggregate_failures do
      %w[/markets/2026/q3 /fr/markets/2026/q3].each do |path|
        emulate_width(320)
        visit path

        expect(page).to have_css("#crypto .asset-table-change", text: "42")
        expect(page.evaluate_script("[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0))
      end
    end
  end
end
