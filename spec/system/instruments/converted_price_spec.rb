# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The price of an instrument in the currency of its reader" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:apple) { create(:stock, symbol: "AAPL", currency: "USD", current_price: 214.06, current_price_date: Date.new(2026, 12, 22)) }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 23, 17))
    create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD", current_price: 1.0703, current_price_date: Date.new(2026, 12, 22))
  end

  def rate(price, **) = live_quote("EURUSD=X", price: price, previous_close: 1.07, zone: "UTC", **)

  it "stands under a last close in dollars on French pages alone, at the rate it names", :aggregate_failures do
    visit "/fr/instruments/#{apple.symbol}"
    expect(page).to have_css(".asset-price-local", exact_text: "soit 200,00 €").and have_css(".asset-price-rate", exact_text: "(1 € = 1,0703 $)")

    visit "/instruments/AAPL"
    expect(page).to have_css(".asset-price", text: "$214.06").and have_no_css(".asset-price-local")
  end

  it "is in dollars on English pages, for shares in euros and funds in pounds", :aggregate_failures do
    create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", currency: "USD", current_price: 1.25, current_price_date: Date.new(2026, 12, 22))
    create(:stock, symbol: "MC.PA", currency: "EUR", current_price: 100, current_price_date: Date.new(2026, 12, 22))
    create(:etf, symbol: "EQQQ.L", currency: "GBP", current_price: 400, current_price_date: Date.new(2026, 12, 22))

    visit "/instruments/MC.PA"
    expect(page).to have_css(".asset-price", text: "€100.00")
    expect(page).to have_css(".asset-price-local", exact_text: "or $107.03").and have_css(".asset-price-rate", exact_text: "(€1 = $1.0703)")

    visit "/instruments/EQQQ.L"
    expect(page).to have_css(".asset-price-local", exact_text: "or $500.00").and have_css(".asset-price-rate", exact_text: "(£1 = $1.2500)")
  end

  it "is in euros on French pages for funds in pounds, at the rate of that pair", :aggregate_failures do
    create(:foreign_exchange, symbol: "EURGBP=X", quote_currency: "GBP", currency: "GBP", current_price: 0.8, current_price_date: Date.new(2026, 12, 22))
    create(:etf, symbol: "EQQQ.L", currency: "GBP", current_price: 400, current_price_date: Date.new(2026, 12, 22))

    visit "/fr/instruments/EQQQ.L"
    expect(page).to have_css(".asset-price-local", exact_text: "soit 500,00 €").and have_css(".asset-price-rate", exact_text: "(1 € = 0,8000 £)")
  end

  it "takes the current price and the current rate, with or without a daily one" do
    Asset.find_by!(symbol: "EURUSD=X").update!(current_price: nil, current_price_date: nil)
    publish(live_quote(apple.symbol, price: 210.0, previous_close: 214.0), rate(1.05))
    visit "/fr/instruments/AAPL"

    expect(page).to have_css(".asset-price-local", exact_text: "soit 200,00 €").and have_css(".asset-price-rate", text: "1,0500 $")
  end

  it "keeps Friday's last rate for the weekend, once the daily price of that day is stored" do
    travel_to(Time.utc(2026, 12, 19, 12))
    apple.update!(current_price_date: Date.new(2026, 12, 18))
    Asset.find_by!(symbol: "EURUSD=X").update!(current_price: 1.0733, current_price_date: Date.new(2026, 12, 18))
    friday = Time.utc(2026, 12, 18, 21, 59)
    publish(rate(1.0703, at: friday, opens_at: friday.beginning_of_day, closes_at: friday))
    visit "/fr/instruments/AAPL"

    expect(page).to have_css(".asset-price-local", exact_text: "soit 200,00 €").and have_css(".asset-price-rate", text: "1,0703 $")
  end

  it "is given for a coin and for gold, and not for what isn't in dollars or in money", :aggregate_failures do
    { "BTC-USD" => :crypto, "GC=F" => :commodity, "VOO" => :etf }.each do |symbol, type|
      create(type, symbol: symbol, currency: "USD", current_price: 107_030, current_price_date: Date.new(2026, 12, 22))
      visit "/fr/instruments/#{symbol}"
      expect(page).to have_css(".asset-price-local", exact_text: "soit 100\u202F000,00 €"), symbol
    end

    { "MC.PA" => [:stock, "EUR"], "NPN.JO" => [:stock, "ZAR"], "^GSPC" => [:index, "USD"], "^TNX" => [:interest_rate, "USD"], "GBPUSD=X" => [:foreign_exchange, "USD"] }.each do |symbol, (type, currency)|
      create(type, symbol: symbol, currency: currency, current_price: 5, current_price_date: Date.new(2026, 12, 22))
      visit "/fr/instruments/#{CGI.escape(symbol)}"
      expect(page).to have_css(".asset-price")
      expect(page).to have_no_css(".asset-price-local"), symbol
    end
  end

  it "is left out if the price or the rate is old, or without a rate", :aggregate_failures do
    old = create(:stock, symbol: "TWTR", currency: "USD", current_price: 53.7, current_price_date: Date.new(2022, 10, 27))
    visit "/fr/instruments/#{old.symbol}"
    expect(page).to have_css(".asset-price", text: "53,70 $").and have_no_css(".asset-price-local")

    pair = Asset.find_by!(symbol: "EURUSD=X")
    [-> { pair.update!(current_price: nil) }, -> { pair.update!(current_price: 1.07, current_price_date: Date.new(2026, 11, 1)) }, -> { pair.destroy! }].each do |change|
      change.call
      visit "/fr/instruments/#{apple.symbol}"
      expect(page).to have_css(".asset-price", text: "214,06 $").and have_no_css(".asset-price-local")
    end
  end

  context "with a currency chosen in the settings of the chart" do
    before do
      create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", currency: "USD", current_price: 1.25, current_price_date: Date.new(2026, 12, 22))
      [apple, *Asset.where(symbol: %w[EURUSD=X GBPUSD=X])].each do |asset|
        seed_asset_values(asset, (Date.new(2026, 12, 14)..Date.new(2026, 12, 22)).select(&:on_weekday?)) { { close: asset.current_price.to_f } }
      end
    end

    def converted(price, rate) = have_css(".asset-price-local", exact_text: price).and(have_css(".asset-price-rate", exact_text: rate))

    # Keeps the next live answer until releaseAnswer() is called.
    def hold_next_answer
      page.execute_script(<<~JS)
        const ask = window.fetch
        window.fetch = (url, options) => {
          if (!String(url).includes("/live-quote")) return ask(url, options)

          window.fetch = ask
          return ask(url, options).then((response) => new Promise((resolve) => { window.releaseAnswer = () => resolve(response) }))
        }
        document.dispatchEvent(new Event("visibilitychange"))
      JS
    end

    # A request that shouldn't leave has had the time to.
    def live_addresses
      page.evaluate_async_script(<<~JS)
        const done = arguments[0]
        setTimeout(() => done(performance.getEntriesByType("resource").map((entry) => entry.name).filter((name) => name.includes("/live-quote"))), 300)
      JS
    end

    it "is in that currency, in both languages", :aggregate_failures do
      visit "/instruments/AAPL?display_currency=GBP"
      expect(page).to converted("or £171.25", "(£1 = $1.2500)")

      visit "/fr/instruments/AAPL?display_currency=GBP"
      expect(page).to converted("soit 171,25 £", "(1 £ = 1,2500 $)")
    end

    it "is in that currency from the first answer, for a share quoted long before the pound here", :aggregate_failures do
      seed_asset_values(apple, (Date.new(2015, 1, 5)..Date.new(2025, 12, 1)).step(7).to_a) { { close: 100.0 } }
      Asset.where(symbol: %w[EURUSD=X GBPUSD=X]).find_each do |pair|
        seed_asset_values(pair, (Date.new(2025, 12, 1)..Date.new(2026, 12, 11)).select(&:on_weekday?)) { { close: 1.25 } }
      end

      ["", "&range=1y", "&range=1m"].each do |range|
        visit "/fr/instruments/AAPL?display_currency=GBP#{range}"
        expect(page).to converted("soit 171,25 £", "(1 £ = 1,2500 $)"), range
      end
    end

    it "stays in that of the language if the one chosen is the instrument's own or unknown", :aggregate_failures do
      %w[USD XXX].each do |currency|
        visit "/fr/instruments/AAPL?display_currency=#{currency}"
        expect(page).to converted("soit 200,00 €", "(1 € = 1,0703 $)"), currency
      end
    end

    it "doesn't go back to the currency of an answer that comes late", :aggregate_failures, :js do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      publish(live_quote("AAPL", price: 214.0, previous_close: 210.0), live_quote("GBPUSD=X", price: 1.25, previous_close: 1.24, zone: "UTC"))
      visit "/instruments/AAPL"
      expect(page).to have_css(".asset-price", text: "$214.00")
      hold_next_answer

      open_chart_settings
      select "£ GBP", from: :display_currency
      find_by_id("apply-period").click
      expect(page).to converted("or £171.20", "(£1 = $1.2500)")

      page.execute_script("window.releaseAnswer()")
      expect(live_addresses.last).to end_with("?currency=GBP")
      expect(page).to converted("or £171.20", "(£1 = $1.2500)")
    end

    it "follows a change of the settings, and keeps it with the next prices", :aggregate_failures, :js do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      publish(live_quote("AAPL", price: 214.0, previous_close: 210.0), rate(1.07), live_quote("GBPUSD=X", price: 1.25, previous_close: 1.24, zone: "UTC"))
      visit "/instruments/AAPL"
      expect(page).to have_css(".asset-price", text: "$214.00").and have_no_css(".asset-price-local")

      open_chart_settings
      select "£ GBP", from: :display_currency
      find_by_id("apply-period").click
      expect(page).to converted("or £171.20", "(£1 = $1.2500)")

      travel 1.second
      publish(live_quote("AAPL", price: 220.0, previous_close: 210.0))
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      expect(page).to converted("or £176.00", "(£1 = $1.2500)")

      select "$ USD", from: :display_currency
      find_by_id("apply-period").click
      expect(page).to have_no_css(".asset-price-local").and have_css(".asset-price", text: "$220.00")

      visit "/instruments/AAPL?display_currency=GBP"
      expect(page).to converted("or £176.00", "(£1 = $1.2500)")
      expect(live_addresses).to contain_exactly(end_with("/instruments/AAPL/live-quote?currency=GBP"))
    end
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      emulate_width(320)
    end

    after { clear_emulated_width }

    it "follows the price and the rate", :aggregate_failures do
      publish(live_quote(apple.symbol, price: 214.06, previous_close: 210.0), rate(1.0703))
      visit "/fr/instruments/AAPL"
      expect(page).to have_css(".asset-price-local", exact_text: "soit 200,00 €")
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)

      travel 1.second
      publish(live_quote("AAPL", price: 220.0, previous_close: 210.0), rate(1.1))
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      expect(page).to have_css(".asset-price-local", exact_text: "soit 200,00 €").and have_css(".asset-price-rate", text: "1,1000 $")
      expect(page).to have_css(".asset-price", text: "220,00 $")
    end
  end
end
