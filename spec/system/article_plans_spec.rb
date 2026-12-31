# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The monthly plan in a guide" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Date.new(2017, 1, 3))
    months = Array.new(13) { |i| Date.new(2016, 1, 1) >> i }
    { "^SP500TR" => "S&P 500 with dividends reinvested", "ARKK" => "ARK Innovation ETF", "VOO" => "Vanguard S&P 500 ETF" }.each do |symbol, name|
      asset = create(symbol.start_with?("^") ? :index : :etf, symbol: symbol, name: name)
      seed_asset_values(asset, months) { |_date, i| { close: i < 12 ? 100 : 200 } }
    end
  end

  def figures = all(".article-plan .big-figures > div").map { |figure| figure.text(normalize_ws: true) }
  def note = find(".article-plan-note").text(normalize_ws: true)

  it "says what it is worth, and simulates the reader's own", :aggregate_failures do
    visit "/articles/how-to-invest-in-stocks"

    expect(page).to have_css(".article-plan", text: "What $200 a month since January 2016 is worth")
    expect(figures).to eq(["S&P 500 with dividends reinvested $5,000 for $2,600 invested"])
    expect(page).to have_css(".article-plan-note", text: "At the close of January 1, 2017, before fees and taxes.", exact_text: true)

    fill_in "Amount", with: "50"
    select "Once", from: "How often"
    click_button "Calculate"
    expect(page).to have_css("h2", text: "$50 in the S&P 500 with dividends reinvested since January 1, 2016 would be worth $100 today.")
  end

  it "compares two assets, in the simulation too", :aggregate_failures do
    visit "/fr/articles/etf-fonds-indiciels-fonds-actifs"

    expect(page).to have_css(".article-plan", text: "200 $ par mois depuis janvier 2016 : ce que vous auriez aujourd'hui")
    expect(figures).to eq(["ARK Innovation ETF 5 000 $ pour 2 600 $ investis", "Vanguard S&P 500 ETF 5 000 $ pour 2 600 $ investis"])

    click_button "Calculer"
    expect(page).to have_select("Actif", selected: "ARKK (ARK Innovation ETF)")
      .and have_select("Comparer avec", selected: "VOO (Vanguard S&P 500 ETF)")
  end

  context "with two currencies, and one market closed on the last day" do
    before do
      travel_to(Date.new(2007, 8, 3))
      months = Array.new(3) { |i| Date.new(2007, 6, 1) >> i }
      seed_asset_values(create(:index, symbol: "^FCHI", name: "CAC 40", currency: "EUR"), months) { { close: 100 } }
      seed_asset_values(create(:index, symbol: "^GSPC", name: "S&P 500"), [*months, Date.new(2007, 8, 2)]) { { close: 100 } }
    end

    it "gives each amount its currency and its date, and says that both leave out dividends", :aggregate_failures do
      visit "/articles/cac-40-historical-returns"
      expect(page).to have_css(".article-plan-title", text: "What €200 or $200 a month since June 2007 is worth")
      expect(figures).to eq(["CAC 40 €600 for €600 invested", "S&P 500 $600 for $600 invested"])
      expect(note).to eq("At the close of August 1, 2007 for CAC 40 and of August 2, 2007 for S&P 500, before fees and taxes. " \
                         "Each amount is in its own currency, without exchange-rate changes. Dividends are left out for CAC 40 and S&P 500.")

      visit "/fr/articles/performance-cac-40-historique"
      expect(note).to eq("À la clôture du 1er août 2007 pour CAC 40 et du 2 août 2007 pour S&P 500, hors frais et impôts. " \
                         "Chaque montant est dans sa devise, sans les variations de change. CAC 40 et S&P 500 : dividendes non compris.")
    end
  end

  context "with five years of prices" do
    before do
      travel_to(Date.new(2020, 3, 2))
      months = Array.new(38) { |i| Date.new(2017, 2, 1) >> i }
      %w[ARKK VOO ^SP500TR].each { |symbol| seed_asset_values(Asset.find_by_symbol(symbol), months) { { close: 200 } } }
    end

    def chart = find(".article-plan .small-chart")
    def readings = JSON.parse(chart["data-chart-reading-points-value"]).map(&:last)

    it "draws what the guide's own asset was worth beside the money paid in", :aggregate_failures do
      visit "/articles/index-funds-vs-etfs-vs-mutual-funds"
      expect(chart).to have_css(".small-chart-title", text: "ARK Innovation ETF: worth at the end of each year, and today", exact_text: true)
      expect(readings).to include("2016 · Worth $2,400 · Invested $2,400", "2017 · Worth $7,200 · Invested $4,800").and have_attributes(size: 5)
      expect(all(".small-chart-scale span").map(&:text)).to start_with("$0", "$5K")

      visit "/fr/articles/etf-fonds-indiciels-fonds-actifs"
      expect(all(".small-chart-scale span").map { it.text.squish }).to start_with("0 $", "5 k $")
      expect(chart).to have_css(".small-chart-title", text: "ARK Innovation ETF : valeur à la fin de chaque année, et aujourd'hui", exact_text: true)
    end

    it "fits a phone with either size of text", :aggregate_failures, :js do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      ["/articles/how-to-invest-in-stocks", "/fr/articles/etf-fonds-indiciels-fonds-actifs"].product([16, 32]).each do |path, size|
        choose_text_size(size)
        emulate_width(320)
        visit path

        expect(page).to have_css(".article-plan .small-chart")
        expect(page_overflow).to eq(0), "#{path} with a text of #{size}"
      end
    ensure
      choose_text_size(16)
      clear_emulated_width
    end
  end

  it "draws no chart for a plan of two years, and has no card without prices", :aggregate_failures do
    visit "/articles/how-to-invest-in-stocks"
    expect(page).to have_css(".article-plan").and have_no_css(".article-plan .small-chart")

    visit "/articles/nasdaq-100-historical-returns"

    expect(page).to have_css("h1").and have_no_css(".article-plan")
  end
end
