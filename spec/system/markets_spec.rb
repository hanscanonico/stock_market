# frozen_string_literal: true

require "rails_helper"

RSpec.describe "How markets did in a year" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 22, 4))
    create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2026, 12, 21))
    seed(:index, "^SP500TR", 100.0, 117.88, 128.0)
    seed(:etf, "AGG", 100.0, 107.19, 106.6)
    seed(:commodity, "GC=F", 2600.0, 4273.6, 3579.5)
    seed(:interest_rate, "^TNX", 4.57, 4.16, 5.01)
    seed(:crypto, "BTC-USD", 93_000.0, 87_000.0, 46_100.0, last: Date.new(2026, 12, 20))
  end

  def seed(factory, symbol, *closes, last: Date.new(2026, 12, 21))
    dates = [Date.new(2024, 12, 31), Date.new(2025, 12, 31), last]
    seed_asset_values(create(factory, symbol: symbol), dates) { |_date, i| { close: closes[i] } }
  end

  it "opens the running year from the footer", :aggregate_failures do
    visit root_path
    click_link "Markets this year"

    expect(page).to have_current_path("/markets/2026")
    expect(page).to have_css("h1", text: "How markets have done in 2026 so far")
    expect(page).to have_text("From the close of Dec 31, 2025. Prices follow the markets while they are open.")
    expect(page).to have_link("All the markets today", href: "/markets-today")
    expect(page).to have_text("The S&P 500 returned +8.6% with dividends, US bonds −0.6%, gold −16.2% and bitcoin −47.0%.")
  end

  it "calls the year finished once most stocks and every market it ranks have its last session", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 1, 6))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2027, 1, 1, 4))
    ko = Asset.find_by!(symbol: "KO")
    { Date.new(2026, 12, 30) => "How markets have done in 2026 so far",
      Date.new(2026, 12, 31) => "How markets have done in 2026 so far" }.each do |session, title|
      ko.update!(current_price_date: session)
      visit "/markets/2026"

      expect(page).to have_css("h1", text: title)
    end

    %w[^SP500TR AGG GC=F ^TNX BTC-USD].each { |symbol| seed_asset_values(Asset.find_by!(symbol: symbol), [Date.new(2026, 12, 31)]) { { close: 100 } } }
    Rails.cache.clear
    visit "/markets/2026"
    expect(page).to have_css("h1", text: "How markets did in 2026")
  end

  it "ranks one market of each kind, best first", :aggregate_failures do
    seed(:etf, "EFA", 80.0, 100.0, 106.04)
    seed(:etf, "EEM", 50.0, 50.0, 49.98)
    seed(:commodity, "CL=F", 70.0, 60.0, 90.0)
    visit "/markets/2026"

    expect(all("#ranked_markets li").map { it.text.squish }).to eq([
      "Crude oil +50.0%", "US stocks +8.6%", "Other developed markets +6.0%", "Emerging markets 0.0%", "US bonds −0.6%", "Gold −16.2%",
      "Bitcoin −47.0%"
    ])
    expect(all("#ranked_markets li").select { it.has_css?(".is-loss") }.pluck(:id)).to eq(%w[ranked_agg ranked_gc_f ranked_btc-usd])
    within("#ranked_markets") { click_link "Gold" }
    expect(page).to have_current_path("/instruments/GC=F")
  end

  it "draws losses to the left of the zero line and gains to its right", :aggregate_failures do
    visit "/markets/2026"

    expect(find("#ranked_markets ol")[:style]).to eq("--zero: 84.6%")
    expect(find("#ranked_btc-usd .market-bar-room > span")[:style]).to eq("--start: 0.0%; --size: 84.6%")
    expect(find("#ranked_sp500tr .market-bar-room > span")[:style]).to eq("--start: 84.6%; --size: 15.4%")
  end

  it "ranks nothing with a single market" do
    Assets::Value.where(asset: Asset.where(symbol: %w[AGG GC=F BTC-USD])).delete_all
    visit "/markets/2026"

    expect(page).to have_css("#us_stocks").and have_no_css("#ranked_markets")
  end

  it "shows each group with its own units and dates", :aggregate_failures do
    visit "/markets/2026"

    within("#us_stocks") { expect(page).to have_css("tr", text: /\^SP500TR\s+128\.\d+\s+▲ \+8\.6%/) }
    within("#commodities") { expect(page).to have_css("tr", text: /Gold\s+GC=F\s+\$3,579\.50\s+▼ −16\.2%/) }
    expect(page).to have_css("#commodities .negative", text: "▼ −16.2%")
    within("#yields") { expect(page).to have_css("tr", text: /10 years\s+\^TNX\s+5\.01%\s+▲ \+0\.85 pts/) }
    within("#bonds") { expect(page).to have_text("Close Dec 21") }
    within("#crypto") { expect(page).to have_text("Close Dec 20") }
    expect(page).to have_no_css("#currencies")
  end

  it "writes the fall of a yield in points, without the colour of a loss", :aggregate_failures do
    visit "/markets/2025"

    within("#yields") do
      expect(page).to have_css("tr", text: /10 years\s+\^TNX\s+4\.16%\s+▼ −0\.41 pts/)
      expect(page).to have_no_css(".negative")
    end
    expect(page).to have_css("#commodities .positive")
  end

  it "gives a change that rounds to zero neither arrow nor colour", :aggregate_failures do
    { "TLT" => 100.049, "LQD" => 99.951, "HYG" => 100.051, "SHY" => 99.949 }.each { |fund, close| seed(:etf, fund, 100.0, 100.0, close) }
    { "^FVX" => 4.0049, "^TYX" => 3.9951, "^IRX" => 3.9949 }.each { |rate, close| seed(:interest_rate, rate, 4.0, 4.0, close) }
    visit "/markets/2026"

    spans = all("#bonds .asset-table-change span, #yields .asset-table-change span").map { |span| [span.text, span[:class]] }
    expect(spans).to eq([
      ["▲ +0.1%", "positive"], ["+0.0%", nil], ["0.0%", nil], ["▼ −0.1%", "negative"], ["▼ −0.6%", "negative"],
      ["▼ −0.01 pts", nil], ["+0.00 pts", nil], ["▲ +0.85 pts", nil], ["+0.00 pts", nil]
    ])
  end

  context "with exchange rates" do
    before do
      seed(:foreign_exchange, "EURUSD=X", 1.0353, 1.1747, 1.0681)
      seed(:foreign_exchange, "USDJPY=X", 157.2, 156.7, 161.69)
    end

    it "writes them as rates, to the fourth decimal for a pair near one", :aggregate_failures do
      visit "/markets/2026"

      within("#currencies") do
        expect(page).to have_css("tr", text: /USDJPY=X\s+161\.69\s+▲ \+3\.2%/)
        expect(page).to have_css("tr", text: /EURUSD=X\s+1\.0681\s+▼ −9\.1%/)
      end
    end
  end

  it "leads to an asset and to the other years", :aggregate_failures do
    visit "/markets/2026"
    click_link "2025"

    expect(page).to have_css("h1", text: "How markets did in 2025")
    expect(page).to have_text("gold +64.4%")
    within("#commodities") { click_link "Gold" }
    expect(page).to have_current_path("/instruments/GC=F")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/markets/2026"

    expect(page).to have_css("h1", text: "Les marchés depuis le début de 2026")
    expect(page).to have_text("Performance du S&P 500, dividendes compris : +8,6 %. Obligations américaines : −0,6 %. Or : −16,2 %.")
    expect(page).to have_css("tr", text: /10 ans.*5,01 %.*\+0,85 pt/m)
  end

  it "has no page for a year without data", :aggregate_failures do
    [2018, 2027].each do |year|
      visit "/markets/#{year}"

      expect(page).to have_http_status(:not_found)
    end
  end

  context "with the new year begun, before its first session" do
    it "sends the new year to the page of the last one", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 2, 9))
      visit "/markets/2027"
      expect(page).to have_current_path("/markets/2026")

      visit "/fr/markets/2027"
      expect(page).to have_current_path("/fr/markets/2026")
    end
  end

  context "without a figure for one of the headlines" do
    before { Assets::Value.where(asset: Asset.find_by_symbol("GC=F")).delete_all }

    it "leaves the sentence out" do
      visit "/markets/2026"

      expect(page).to have_no_text("The S&P 500 returned")
    end
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
    end

    after { clear_emulated_width }

    it "shows every column whole and opens an asset from anywhere on its row", :aggregate_failures do
      emulate_width(320)
      visit "/fr/markets/2026"

      expect(page).to have_css("#crypto")
      hidden = page.evaluate_script("[...document.querySelectorAll('.assets-table-container, .market-bar, .market-bar > span')].filter((el) => el.scrollWidth > el.clientWidth).length")
      expect(hidden).to eq(0)
      page.driver.browser.action.move_to(find("#bonds td.asset-table-change").native).click.perform
      expect(page).to have_current_path("/fr/instruments/AGG")
    end
  end
end
