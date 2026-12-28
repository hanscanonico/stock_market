# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The monthly plan in a guide" do
  before do
    driven_by(:rack_test)
    months = Array.new(13) { |i| Date.new(2016, 1, 1) >> i }
    { "^SP500TR" => "S&P 500 with dividends reinvested", "ARKK" => "ARK Innovation ETF", "VOO" => "Vanguard S&P 500 ETF" }.each do |symbol, name|
      asset = create(symbol.start_with?("^") ? :index : :etf, symbol: symbol, name: name)
      seed_asset_values(asset, months) { |_date, i| { close: i < 12 ? 100 : 200 } }
    end
  end

  def figures = all(".article-plan .big-figures > div").map { |figure| figure.text(normalize_ws: true) }

  it "says what it is worth, and simulates the reader's own", :aggregate_failures do
    visit "/articles/how-to-invest-in-stocks"

    expect(page).to have_css(".article-plan", text: "What $200 a month since January 2016 is worth")
    expect(figures).to eq(["S&P 500 with dividends reinvested $4,800 for $2,400 invested"])
    expect(page).to have_css(".article-plan-note", text: "At the close of January 1, 2017, before fees and taxes.", exact_text: true)

    fill_in "Amount", with: "50"
    select "Once", from: "How often"
    click_button "Calculate"
    expect(page).to have_css("h2", text: "$50 in S&P 500 with dividends reinvested since January 1, 2016 would be worth $100 today.")
  end

  it "compares two assets, in the simulation too", :aggregate_failures do
    visit "/fr/articles/etf-fonds-indiciels-fonds-actifs"

    expect(page).to have_css(".article-plan", text: "Ce que valent 200 $ par mois depuis janvier 2016")
    expect(figures).to eq(["ARK Innovation ETF 4 800 $ pour 2 400 $ investis", "Vanguard S&P 500 ETF 4 800 $ pour 2 400 $ investis"])

    click_button "Calculer"
    expect(page).to have_select("Actif", selected: "ARKK (ARK Innovation ETF)")
      .and have_select("Comparer avec", selected: "VOO (Vanguard S&P 500 ETF)")
  end

  it "says which index leaves out dividends, and gives both currencies", :aggregate_failures do
    months = Array.new(3) { |i| Date.new(2007, 6, 1) >> i }
    seed_asset_values(create(:index, symbol: "^FCHI", name: "CAC 40", currency: "EUR"), months) { { close: 100 } }
    seed_asset_values(create(:index, symbol: "^GSPC", name: "S&P 500"), months) { { close: 100 } }
    visit "/articles/cac-40-historical-returns"

    expect(page).to have_css(".article-plan-title", text: "What €200 or $200 a month since June 2007 is worth")
    expect(figures.last).to eq("S&P 500 $400 for $400 invested")
    expect(page).to have_css(".article-plan-note", text: /Dividends are left out for CAC 40.* and S&P 500\.\z/)
  end

  it "has no card without prices" do
    visit "/articles/nasdaq-100-historical-returns"

    expect(page).to have_css("h1").and have_no_css(".article-plan")
  end

  it "fits a phone with either size of text", :aggregate_failures, :js do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    ["/articles/how-to-invest-in-stocks", "/fr/articles/etf-fonds-indiciels-fonds-actifs"].product([16, 32]).each do |path, size|
      choose_text_size(size)
      emulate_width(320)
      visit path

      expect(page).to have_css(".article-plan")
      expect(page_overflow).to eq(0), "#{path} with a text of #{size}"
    end
  ensure
    choose_text_size(16)
    clear_emulated_width
  end
end
