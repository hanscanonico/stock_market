# frozen_string_literal: true

require "rails_helper"

RSpec.describe "How markets did on a day" do
  include ActiveSupport::Testing::TimeHelpers

  # A Thursday and a Friday, then a Monday and a Tuesday.
  let(:dates) { [Date.new(2026, 11, 5), Date.new(2026, 11, 6), Date.new(2026, 11, 9), Date.new(2026, 11, 10)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 11, 11, 9))
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 11, 11, 4))
    seed(:index, "^GSPC", 7000.0, 7070.0, 6928.6, 6928.6)
    seed(:index, "^FCHI", 8000.0, 7980.0, 7980.0, 8059.8)
    seed(:etf, "XLK", 200.0, 202.0, 195.94, 196.0)
    seed(:etf, "AGG", 100.0, 100.0, 100.04, 99.5)
    seed(:commodity, "GC=F", 4000.0, 4000.0, 4100.0, 4100.0)
    seed(:interest_rate, "^TNX", 4.16, 4.2, 4.12, 4.1)
    seed(:foreign_exchange, "EURUSD=X", 1.1, 1.2, 1.3, 1.4)
    seed(:stock, "KO", 70.0, 70.7, 72.0, 72.0)
    seed(:stock, "PEP", 150.0, 150.0, 120.0, 132.0)
    seed(:crypto, "BTC-USD", 90_000.0, 91_000.0, 95_000.0, 96_000.0)
    seed_asset_values(Asset.find_by_symbol("BTC-USD"), [Date.new(2026, 11, 8)]) { { close: 100_000.0 } }
  end

  def seed(factory, symbol, *closes)
    asset = create(factory, symbol: symbol)
    seed_asset_values(asset, dates) { |_date, i| { close: closes[i], volume: 1_000_000 } }
    asset.refresh_price_cache!
  end

  it "shows what each market did from one close to the next", :aggregate_failures do
    visit "/markets/2026/11/09"

    expect(page).to have_css("h1", text: "How markets did on Monday, November 9, 2026")
    expect(page).to have_text("From the close of Nov 6, 2026 to the close of Nov 9, 2026.")
    expect(page).to have_css("#market_headlines", exact_text: "The S&P 500 fell 2.00% to 6,928.60 points. In Paris, the CAC 40 closed unchanged, at 7,980.00 points.")
    within("#sectors") { expect(page).to have_css("tr", text: /XLK\s+▼ −3\.00%/) }
    within("#commodities") { expect(page).to have_css("tr", text: /Gold\s+GC=F\s+\$4,100\.00\s+▲ \+2\.50%/) }
    within("#yields") { expect(page).to have_css("tr", text: /10 years\s+\^TNX\s+4\.12%\s+▼ −0\.08 pts/) }
    within("#crypto") { expect(page).to have_text("From the close of Nov 8, 2026").and have_css("tr", text: /▼ −5\.00%/) }
    expect(page).to have_no_text("EURUSD=X")
  end

  it "names the stocks that moved the most that day", :aggregate_failures do
    visit "/markets/2026/11/09"

    rises, falls = page.all(".movers-lists > div").map(&:text)
    expect(rises).to match(/KO.*\+1\.8%/m)
    expect(falls).to match(/PEP.*−20\.0%.*\+10\.0%/m)
    expect(page).to have_text("(2 that day)").and have_text("$10 million or more")
  end

  it "leaves out the yields of a day the bond market was closed", :aggregate_failures do
    seed_asset_values(Asset.find_by_symbol("^TNX"), [Date.new(2026, 11, 11)]) { { close: 4.12 } }
    seed_asset_values(Asset.find_by_symbol("^GSPC"), [Date.new(2026, 11, 11)]) { { close: 6930.0 } }
    seed_asset_values(Asset.find_by_symbol("AGG"), [Date.new(2026, 11, 11)]) { { close: 99.6 } }
    Asset.where(symbol: %w[KO PEP AGG GC=F]).update_all(current_price_date: Date.new(2026, 11, 11))
    visit "/markets/2026/11/11"

    expect(page).to have_css("#us_stocks")
    expect(page).to have_no_css("#yields").and have_no_text("In Paris")
    expect(page).to have_no_css(".movers-lists")
  end

  it "says since which close Paris's change runs after a day off in New York alone", :aggregate_failures do
    [["^GSPC", 7000.0], ["AGG", 99.0], ["GC=F", 4200.0]].each do |symbol, close|
      seed_asset_values(Asset.find_by_symbol(symbol), [Date.new(2026, 11, 13)]) { { close: close } }
    end
    seed_asset_values(Asset.find_by_symbol("^FCHI"), [Date.new(2026, 11, 12), Date.new(2026, 11, 13)]) { |_date, i| { close: [8000.0, 8080.0][i] } }
    travel_to(Time.utc(2026, 11, 14, 9))
    Asset.where(symbol: %w[KO PEP AGG GC=F ^GSPC]).update_all(current_price_date: Date.new(2026, 11, 13))
    visit "/markets/2026/11/13"

    expect(page).to have_css("#market_headlines", text: "In Paris, the CAC 40 rose 1.00% to 8,080.00 points. That is since its close of Nov 12, 2026.")
  end

  it "leads to the sessions around it, over the weekend, and stops at the last one", :aggregate_failures do
    visit "/markets/2026/11/09"
    click_link "← Friday, November 6, 2026"
    expect(page).to have_current_path("/markets/2026/11/06")
    click_link "Monday, November 9, 2026 →"
    click_link "Tuesday, November 10, 2026 →"

    expect(page).to have_css("#market_headlines", text: "The S&P 500 closed unchanged, at 6,928.60 points. In Paris, the CAC 40 rose 1.00% to 8,059.80 points.")
    expect(page).to have_no_link(text: "→")
  end

  it "opens the session of the date someone picks, or the last one before it", :aggregate_failures do
    visit "/markets-today"
    fill_in "How did markets do on another day?", with: "2026-11-09"
    click_button "Show the day"
    expect(page).to have_current_path("/markets/2026/11/09")
    expect(page).to have_field("How did markets do on another day?", with: "2026-11-09")

    fill_in "How did markets do on another day?", with: "2026-11-08"
    click_button "Show the day"
    expect(page).to have_current_path("/markets/2026/11/06")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/markets/2026/11/09"

    expect(page).to have_css("h1", text: "Les marchés le lundi 9 novembre 2026")
    expect(page).to have_title(/\ALa bourse le 9 novembre 2026/)
    expect(page).to have_css("#market_headlines", text: /Le S&P 500 a perdu 2,00[[:space:]]%, à 6[[:space:]]928,60 points\. À Paris, le CAC 40 a terminé inchangé, à 7[[:space:]]980,00 points\./)
    fill_in "Et un autre jour", with: "2026-11-10"
    click_button "Afficher ce jour"
    expect(page).to have_current_path("/fr/markets/2026/11/10")
  end

  it "is reached from the worst and best days of the S&P 500", :aggregate_failures do
    visit "/best-and-worst-days"
    expect(page).to have_no_link("Nov 10, 2026")
    click_link "Nov 9, 2026"

    expect(page).to have_current_path("/markets/2026/11/09")
  end

  it "is reached from the latest sessions of New York's indexes", :aggregate_failures do
    year_before = (Date.new(2025, 9, 1)..Date.new(2026, 11, 4)).select(&:on_weekday?)
    %w[^GSPC ^FCHI].each do |symbol|
      seed_asset_values(Asset.find_by_symbol(symbol), year_before) { { close: 6900.0 } }
    end
    visit "/latest-sessions"
    sessions = page.all("table").map { |table| table.all("tbody th").first(2) }

    expect(sessions.map { |days| days.map(&:text) }).to eq([["Nov 10, 2026", "Nov 9, 2026"]] * 2)
    expect(sessions.last.flat_map { |day| day.all("a").to_a }).to be_empty
    sessions.first.last.click_link("Nov 9, 2026")
    expect(page).to have_current_path("/markets/2026/11/09")
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
    end

    after { clear_emulated_width }

    it "shows every column whole", :aggregate_failures do
      %w[/markets/2026/11/09 /fr/markets/2026/11/09].each do |path|
        emulate_width(320)
        visit path

        expect(page).to have_css("#yields table")
        cut = page.evaluate_script("[...document.querySelectorAll('main table')].filter((table) => table.scrollWidth > table.parentElement.clientWidth).length")
        expect(cut).to eq(0), path
        expect(page.evaluate_script("document.documentElement.scrollWidth <= innerWidth")).to be(true), path
      end
    end
  end
end
