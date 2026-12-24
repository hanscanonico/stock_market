# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Biggest one-day stock moves" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) { [Date.new(2024, 12, 30), Date.new(2024, 12, 31), Date.new(2025, 7, 1), Date.new(2025, 12, 31), Date.new(2026, 1, 2), Date.new(2026, 8, 19), Date.new(2026, 12, 21)] }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
    stock_closing("MRNA", "Moderna, Inc.", 40.0, 40.0, 40.0, 41.0, 41.0, 113.57, 105.05)
    stock_closing("SMCI", "Super Micro Computer, Inc.", 50.0, 50.0, 35.0, 36.0, 24.0, 24.0, 29.4)
    stock_closing("KO", "The Coca-Cola Company", 60.0, 60.0, 60.0, 60.0, 60.0, 60.0, 52.8)
  end

  def stock_closing(symbol, name, *closes)
    seed_asset_values(create(:stock, symbol: symbol, name: name, currency: "USD"), sessions) { |_date, i| { close: closes[i], volume: 1_000_000 } }
  end

  def rows(heading) = find("h2", text: heading, exact_text: true).find(:xpath, "..").all("tbody tr").map { |row| row.text.squish }

  it "opens from the footer, then leads to the year before and to a stock", :aggregate_failures do
    visit root_path
    within("footer") { click_link "Biggest one-day stock moves" }

    expect(page).to have_css("h1", text: "The biggest one-day moves of US stocks in 2026", exact_text: true)
    expect(page).to have_text("Falls of 20% or more from one close to the next in 2026: 1. Rises of 20% or more: 2.")
    expect(rows("Largest falls")).to eq(["Super Micro Computer, Inc. SMCI · Jan 2 −33.3% +22.5%", "The Coca-Cola Company KO · Dec 21 −12.0% —"])
    expect(rows("Largest rises")).to eq(["Moderna, Inc. MRNA · Aug 19 +177.0% −7.5%", "Super Micro Computer, Inc. SMCI · Dec 21 +22.5% —"])
    expect(page).to have_text("Covers the US-listed stocks we follow (3 in 2026), not the whole market")

    click_link "The biggest one-day moves of US stocks in 2025"
    expect(page).to have_current_path("/biggest-stock-moves/2025")
    expect(rows("Largest falls")).to eq(["Super Micro Computer, Inc. SMCI · Jul 1 −30.0% −16.0%"])
    expect(page).to have_text("Largest rises No stock rose by 10% or more.", normalize_ws: true)
    expect(page).to have_no_link("The biggest one-day moves of US stocks in 2025")
    click_link "← The latest moves"
    expect(page).to have_current_path("/biggest-stock-moves")
    expect(page).to have_no_link("← The latest moves")
    click_link "The biggest one-day moves of US stocks in 2025"
    click_link "Super Micro Computer, Inc."
    expect(page).to have_current_path("/instruments/SMCI")
  end

  it "reads in French", :aggregate_failures do
    visit "/fr/biggest-stock-moves"

    expect(page).to have_title(/\APlus fortes hausses et baisses en un jour en 2026, actions US/)
    expect(page).to have_css("h1", text: "Les plus fortes variations d'actions américaines en un jour en 2026", exact_text: true)
    expect(page.html).to include("en 2026\u00a0: 1. Hausses de 20\u00a0% ou plus\u00a0: 2.")
    expect(rows("Plus fortes hausses").first).to eq("Moderna, Inc. MRNA · 19 août +177,0 % −7,5 %")
  end

  it "says that no stock fell in a year with rises alone", :aggregate_failures do
    travel_to(Time.utc(2027, 1, 5, 9))
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2026, 12, 31), Date.new(2027, 1, 4)]) { |_date, i| { close: [30.0, 39.0][i], volume: 1_000_000 } } }
    visit "/biggest-stock-moves"

    expect(page).to have_text("Largest falls No stock fell by 10% or more. Largest rises", normalize_ws: true)
    expect(rows("Largest rises").size).to eq(3)

    visit "/fr/biggest-stock-moves"
    expect(page).to have_text("Plus fortes baisses Aucune action n'a baissé de 10 % ou plus. Plus fortes hausses", normalize_ws: true)
  end

  it "has a page for each finished year since 2025", :aggregate_failures do
    visit "/biggest-stock-moves/2026"
    expect(page).to have_current_path("/biggest-stock-moves")

    %w[2024 2027 0000].each do |year|
      visit "/biggest-stock-moves/#{year}"

      expect(page).to have_http_status(:not_found), year
    end
  end

  it "moves on to the new year at its first session", :aggregate_failures do
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2026, 12, 31)]) { { close: 30.0, volume: 1_000_000 } } }
    travel_to(Time.utc(2027, 1, 1, 9))
    visit "/biggest-stock-moves"
    expect(page).to have_css("h1", text: "in 2026")

    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2027, 1, 4)]) { { close: 21.0, volume: 1_000_000 } } }
    travel_to(Time.utc(2027, 1, 5, 9))
    visit "/biggest-stock-moves"
    expect(page).to have_css("h1", text: "in 2027")
    expect(rows("Largest falls").size).to eq(3)
    click_link "The biggest one-day moves of US stocks in 2026"
    expect(page).to have_current_path("/biggest-stock-moves/2026")
  end

  context "without prices" do
    before { Asset.update_all(current_price_date: nil) }

    it "says so" do
      visit "/biggest-stock-moves"

      expect(page).to have_css("h1", text: "in 2026")
      expect(page).to have_no_css("table")
    end
  end

  context "with a phone", :js do
    before { driven_by(:selenium_chrome_headless) }

    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows every figure without scrolling sideways", :aggregate_failures do
      emulate_width(320)
      visit "/fr/biggest-stock-moves"

      expect(page).to have_css("tbody .asset-table-change", count: 8)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("Math.max(...[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth))")).to eq(0)
    end
  end
end
