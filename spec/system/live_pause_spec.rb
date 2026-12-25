# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pausing live prices", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: 2.days.ago.to_date)
    publish(live_quote("AAPL", price: 102.5))
  end

  def come_back_to_the_page = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  # What a browser tells a tab once another one has changed its storage.
  def from_another_tab(change)
    page.execute_script("#{change}; window.dispatchEvent(new StorageEvent('storage', { key: 'live_prices' }))")
  end

  def move_to(price)
    travel(1.second)
    publish(live_quote("AAPL", price: price))
    come_back_to_the_page
  end

  # A request that shouldn't leave has had the time to. The header has its own.
  def live_requests
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      setTimeout(() => done(performance.getEntriesByType("resource").filter((entry) => entry.name.includes("/live-quote")).length), 300)
    JS
  end

  it "keeps the prices still until they are resumed", :aggregate_failures do
    visit instrument_path("AAPL")
    within("main") { click_on "Pause updates" }
    expect(page).to have_css(".live-quote-status", exact_text: "Paused")

    asked = live_requests
    move_to(97.25)
    expect(live_requests).to eq(asked)
    expect(page).to have_css(".asset-price", text: "$102.50")

    within("main") { click_on "Resume updates" }
    expect(page).to have_css(".asset-price", text: "$97.25").and have_css(".live-quote-status", exact_text: "Live")
  end

  it "asks once for the price of the next pages, which stay still as well", :aggregate_failures do
    visit instrument_path("AAPL")
    within("main") { click_on "Pause updates" }
    travel(1.second)
    publish(live_quote("AAPL", price: 97.25))

    visit "/fr/instruments/AAPL"
    expect(page).to have_css(".asset-price", text: "97,25 $").and have_css(".live-quote-status", exact_text: "En pause")
    expect(page).to have_button("Reprendre l'actualisation", count: 1)
    move_to(95)
    expect(live_requests).to eq(1)
    expect(page).to have_css(".asset-price", text: "97,25 $")
  end

  it "goes without a browser that refuses its storage", :aggregate_failures do
    refusal = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      Object.defineProperty(window, "localStorage", { get() { throw new DOMException("refused", "SecurityError") } })
    JS
    visit instrument_path("AAPL")
    expect(page).to have_css(".live-quote-status", exact_text: "Live")

    within("main") { click_on "Pause updates" }
    expect(page).to have_css(".live-quote-status", exact_text: "Paused").and have_button("Resume updates")
  ensure
    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: refusal["identifier"])
  end

  it "still answers the choice of a period" do
    travel(1.second)
    publish(live_quote("AAPL", price: 102.5, points: [[20.minutes.ago.to_i, 101.0], [5.minutes.ago.to_i, 103.0]]))
    LiveQuotes::WeekBoard.write(live_week("AAPL", Array.new(40) { |i| [((40 - i) * 3).hours.ago.to_i, 100.0 + i] }))
    visit instrument_path("AAPL")
    within("main") { click_on "Pause updates" }
    click_on "5 days"

    expect(page).to have_css(".chart-period[aria-pressed=true]", text: "5 days").and have_css(".day-chart-caption", text: "First price shown")
  end

  it "drops the answer to a request that left before the pause", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_css(".live-quote-status", exact_text: "Live")
    page.execute_script(<<~JS)
      const ask = window.fetch
      window.fetch = async (url, options) => {
        const answer = await ask(url, options)
        if (options.headers["X-Prices-Paused"]) return answer

        return new Promise((give) => {
          window.letItCome = () => give(answer)
          document.documentElement.dataset.held = ""
        })
      }
    JS
    come_back_to_the_page
    expect(page).to have_css("html[data-held]")
    within("main") { click_on "Pause updates" }
    expect(page).to have_css(".live-quote-status", exact_text: "Paused")

    page.evaluate_async_script("window.letItCome(); setTimeout(arguments[0], 300)")
    expect(page).to have_css(".live-quote-status", exact_text: "Paused", wait: 0)
  end

  it "follows the choice made in another tab", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_css(".live-quote-status", exact_text: "Live")
    from_another_tab('localStorage.setItem("live_prices", "paused")')
    expect(page).to have_css(".live-quote-status", exact_text: "Paused").and have_button("Resume updates")

    from_another_tab('localStorage.removeItem("live_prices")')
    expect(page).to have_css(".live-quote-status", exact_text: "Live").and have_button("Pause updates")

    # Nothing redraws the button of the footer.
    visit instruments_path(search: "a")
    from_another_tab('localStorage.setItem("live_prices", "paused")')
    within("footer") { expect(page).to have_button("Resume updates") }
    page.refresh
    within("footer") { expect(page).to have_button("Resume updates").and have_no_button("Pause updates") }
  end

  describe "the place of its button" do
    def places = all(".live-pause").map { |button| button.ancestor("main, footer").tag_name }

    def expect_one_in(place)
      expect(page).to have_css("#{place} .live-pause", count: 1)
      expect(places).to eq([place])
    end

    it "is beside the price, also of a trade before the opening", :aggregate_failures do
      visit instrument_path("AAPL")
      expect_one_in("main")

      closing = Time.utc(2026, 12, 23, 21)
      travel_to(closing + 16.hours)
      Asset.find_by!(symbol: "AAPL").update!(current_price_date: Date.new(2026, 12, 23))
      publish(live_quote("AAPL", price: 100.0, at: closing, opens_at: closing - 6.5.hours, closes_at: closing,
                                 extended: extended_hours(:before, price: 101.0, at: 1.minute.ago, closes_at: 12.hours.from_now)))
      visit instrument_path("AAPL")
      expect(page).to have_text("Pre-market $101.00")
      expect_one_in("main")
    end

    it "is beside the prices of the pages made of them", :aggregate_failures do
      user = create(:user)
      create(:watchlist_item, user: user, asset: Asset.find_by!(symbol: "AAPL"))
      create(:index, symbol: "^GSPC", current_price: 100, current_price_date: Date.new(2026, 12, 22))
      login_as(user, scope: :user)

      [root_path, current_markets_path, watchlist_path].each do |path|
        visit path
        expect_one_in("main")
      end
    end

    it "is the footer on the other pages that follow prices, and nowhere without them", :aggregate_failures do
      visit instruments_path(search: "a")
      expect_one_in("footer")
      within("footer") { click_on "Pause updates" }
      expect(page).to have_css(".asset-table-row .live-quote-status", exact_text: "Paused")

      visit about_path
      expect(page).to have_no_css(".live-pause")
    end

    it "is the footer once a simulation brings a price to a page without", :aggregate_failures do
      apple = Asset.find_by!(symbol: "AAPL")
      seed_asset_values(apple, Array.new(4) { |i| Date.new(2026, 9, 22) >> i }) { { close: 100 } }
      visit investment_simulations_path
      expect(page).to have_no_css(".live-pause")

      page.execute_script("document.querySelector('turbo-frame#simulation_results').src = arguments[0]",
                          investment_simulations_path(asset_symbol: "AAPL", start_date: "2026-09-22", amount: 100))
      expect(page).to have_css("#live_simulation")
      expect_one_in("footer")
    end

    it "is nowhere once live prices are switched off" do
      Flipper.disable(:live_quotes)
      visit root_path

      expect(page).to have_no_css(".live-pause", visible: :all)
    end
  end
end
