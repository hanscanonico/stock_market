# frozen_string_literal: true

require "rails_helper"

RSpec.describe "US stocks in a currency" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    travel_to(Time.zone.local(2026, 12, 20, 12))
    asset_with(:foreign_exchange, "EURUSD=X", "Euro", [1.28, 1.25, 1.0], base_currency: "EUR", quote_currency: "USD")
    asset_with(:foreign_exchange, "USDCAD=X", "Canada", [1.25, 1.6, 1.2], base_currency: "USD", quote_currency: "CAD")
    asset_with(:stock, "MSFT", "Microsoft Corporation", [80, 100, 90])
    asset_with(:stock, "NVDA", "NVIDIA Corporation", [40, 50, 60])
    asset_with(:stock, "NKE", "Nike Inc.", [100, 100, 50])
  end

  def asset_with(type, symbol, name, closes, **)
    asset = create(type, symbol: symbol, name: name, currency: "USD", **)
    dates = [Date.new(2025, 12, 19), Date.new(2025, 12, 31), Date.new(2026, 12, 18)]
    seed_asset_values(asset, dates) { |_date, i| { close: closes[i] } }
    asset.update!(current_price: closes.last, current_price_date: dates.last)
  end

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "ranks them by their return in euros, beside the one in dollars", :aggregate_failures do
      visit "/market-statistics"
      click_link "US stocks in your currency"

      expect(page).to have_css("h1", text: "US stocks in euros: their returns in 2026")
      expect(table_rows).to eq(["NVDA NVIDIA Corporation €60.00 +50.0% +20.0% in $ +92.0% +50.0% in $ —",
                                "MSFT Microsoft Corporation €90.00 +12.5% −10.0% in $ +44.0% +12.5% in $ —",
                                "NKE Nike Inc. €50.00 −37.5% −50.0% in $ −36.0% −50.0% in $ —"])
      expect(page).to have_text("Since the start of 2026, the US dollar has gained 25.0% against the euro. The median return of these " \
                                "3 stocks is +12.5% in euros, and −10.0% in US dollars. 1 of them fell in US dollars but rose in euros.")
      expect(page).to have_text("At the last close, one US dollar was worth €1.0000.")
    end

    it "leads to the S&P 500 year by year in that currency" do
      visit "/fr/us-stocks-in-canadian-dollars"
      click_link "Le S&P 500 en dollars canadiens, année par année"

      expect(page).to have_current_path("/fr/sp-500-in-canadian-dollars")
    end

    it "leads to each stock in that currency, out of the reach of search engines" do
      visit "/us-stocks-in-canadian-dollars"

      expect(page).to have_css("a.row-link[rel=nofollow][href='/instruments/NVDA?display_currency=CAD']", text: "NVIDIA Corporation")
    end

    it "counts the stocks whose gain a weaker dollar took away", :aggregate_failures do
      visit "/us-stocks-in-canadian-dollars"

      expect(page).to have_text("the US dollar has lost 25.0% against the Canadian dollar")
      expect(page).to have_text("1 of them rose in US dollars but fell in Canadian dollars.")
    end

    it "ranks over another period and leads to the other currencies", :aggregate_failures do
      visit "/us-stocks-in-canadian-dollars"
      expect(page).to have_css("nav a[aria-current]", text: "Market stats")
      click_link "1 year"

      expect(page).to have_current_path("/us-stocks-in-canadian-dollars?period=year")
      expect(page).to have_text("Over the past year, the US dollar has lost 4.0% against the Canadian dollar.")
      expect(page).to have_css("link[rel=canonical][href$='/us-stocks-in-canadian-dollars']", visible: :all)
      expect(page).to have_css("h1 + p", exact_text: "Also in euros, in pounds, in Australian dollars, in Swiss francs, in Indian rupees")
      click_link "in euros"
      expect(page).to have_current_path("/us-stocks-in-euros?period=year")
    end

    it "reads in French, and its links stay in French", :aggregate_failures do
      visit "/fr/us-stocks-in-euros"

      expect(page).to have_css("h1", text: /Les actions américaines en euros.: leurs performances en 2026/)
      expect(page).to have_text(/le dollar américain a gagné 25,0.% face à l'euro/)
      expect(page).to have_text("L'une d'entre elles a reculé en dollars américains, mais progressé en euros.")
      expect(page).to have_link("en livres sterling", href: "/fr/us-stocks-in-pounds").and have_link("NVIDIA Corporation", href: "/fr/instruments/NVDA?display_currency=EUR")
    end

    it "says so of a dollar that hardly moved, and counts nothing then" do
      Assets::Value.where(asset: Asset.find_by_symbol("EURUSD=X")).update_all(close: 1.25)
      visit "/us-stocks-in-euros"

      expect(page).to have_css("p", exact_text: "Since the start of 2026, the US dollar has hardly moved against the euro. " \
                                                "The median return of these 3 stocks is −10.0% in euros, and −10.0% in US dollars. " \
                                                "These figures are those of the close of Dec 18, 2026.")
    end

    it "says so without prices" do
      Asset.by_type(:stock).update_all(current_price_date: nil)
      visit "/us-stocks-in-euros"

      expect(page).to have_text("US stocks in euros: their returns in 2026").and have_no_css("table")
    end

    it "is not found for another currency" do
      expect(page.driver.get("/us-stocks-in-shells").status).to eq(404)
    end
  end

  context "with live prices, on a phone", :js do
    include_context "with live quotes"

    it "keeps the price beside the name and each return under its period", :aggregate_failures do
      publish(live_quote("NVDA", price: 63.0, previous_close: 60.0))
      emulate_width(320)
      visit "/us-stocks-in-euros"

      expect(page).to have_css(".group-returns tbody tr:first-child .asset-table-price", text: "€63.00")
      expect(page.evaluate_script(<<~JS)).to eq([true, true, true])
        (() => {
          const box = selector => [...document.querySelectorAll(`.group-returns ${selector}`)].map(cell => cell.getBoundingClientRect())
          const [name, price] = box("tbody tr:first-child :is(.instrument-name, .asset-table-price)")
          const periods = box("thead .asset-table-return").map(cell => cell.left)
          const returns = box("tbody tr:first-child .asset-table-return")
          return [price.top < name.bottom, Math.round(returns.at(-1).right) === Math.round(price.right),
            JSON.stringify(periods) === JSON.stringify(returns.map(cell => cell.left))]
        })()
      JS
    ensure
      clear_emulated_width
    end
  end

  it "keeps the spaces of the returns in dollars in French, where those of the figures above are narrowed", :js do
    visit "/fr/us-stocks-in-euros"

    expect(page.evaluate_script(<<~JS)).to eq([true, "0px"])
      [".asset-table-return", ".asset-table-return .asset-table-price-date"]
        .map(cell => getComputedStyle(document.querySelector(`tbody ${cell}`)).wordSpacing)
        .map((space, index) => index === 0 ? parseFloat(space) < 0 : space)
    JS
  end

  it "fits a 320 px phone, price and three periods in view", :aggregate_failures, :js do
    emulate_width(320)
    visit "/us-stocks-in-canadian-dollars"

    expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
    expect(page.evaluate_script("Math.max(...[...document.querySelectorAll('.group-returns td')].map(cell => cell.getBoundingClientRect().right))")).to be <= 304
  ensure
    clear_emulated_width
  end
end
