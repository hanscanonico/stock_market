# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The price in the tab of an instrument page", :js do
  include_context "with live quotes"

  before { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: 2.days.ago.to_date) }

  let(:usual) { "Apple (AAPL) - Price & Chart | VantageLedger" }

  def put_page(hidden:)
    page.execute_script(<<~JS, hidden)
      Object.defineProperty(document, "hidden", { value: arguments[0], configurable: true })
      document.dispatchEvent(new Event("visibilitychange"))
    JS
  end

  # Timers of a minute and more can't be waited for.
  def quick_timers = "const wait = window.setTimeout; window.setTimeout = (run, ms) => wait(run, ms / 100)"
  def hasten_timers = page.execute_script(quick_timers)

  def open_in_the_background
    browser = page.driver.browser
    script = browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      Object.defineProperty(document, "hidden", { value: true, configurable: true });
      { #{quick_timers} }
    JS
    visit instrument_path("AAPL")
    yield
  ensure
    browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", **script)
  end

  def count_questions
    page.execute_script("window.questions = 0; const ask = window.fetch; window.fetch = (...all) => { window.questions++; return ask(...all) }")
  end

  def questions_within(seconds)
    before = page.evaluate_script("window.questions")
    sleep seconds
    page.evaluate_script("window.questions") - before
  end

  def open_page(quote = nil)
    publish(quote) if quote
    visit instrument_path("AAPL")
    expect(page).to have_css(".asset-price")
  end

  it "shows while another page is on screen, and follows the market", :aggregate_failures do
    open_page(live_quote("AAPL", price: 102.5))
    hasten_timers
    expect(page).to have_title(usual, exact: true)

    put_page(hidden: true)
    expect(page).to have_title("$102.50 +2.50% AAPL", exact: true)

    publish(live_quote("AAPL", price: 97.25))
    expect(page).to have_title("$97.25 -2.75% AAPL", exact: true)

    put_page(hidden: false)
    expect(page.title).to eq(usual)
  end

  it "follows the market on a page opened in the background", :aggregate_failures do
    publish(live_quote("AAPL", price: 102.5))
    open_in_the_background do
      expect(page).to have_title("$102.50 +2.50% AAPL", exact: true)

      publish(live_quote("AAPL", price: 97.25))
      expect(page).to have_title("$97.25 -2.75% AAPL", exact: true)
    end
  end

  it "gives way to the title once nothing refreshes it", :aggregate_failures do
    open_page(live_quote("AAPL", price: 102.5))
    page.execute_script("window.fetch = () => Promise.reject()")
    hasten_timers
    put_page(hidden: true)

    expect(page).to have_title("$102.50")
    expect(page).to have_title(usual, exact: true)
  end

  it "is refreshed once a minute, for an hour", :aggregate_failures do
    open_page(live_quote("AAPL", price: 102.5))
    count_questions
    hasten_timers
    publish(live_quote("AAPL", price: 102.5))
    put_page(hidden: true)
    expect(questions_within(2)).to be_between(1, 3)
    expect(page.title).to eq("$102.50 +2.50% AAPL")

    page.execute_script("const now = Date.now; Date.now = () => now() + 3_600_000")
    sleep 0.7
    expect(questions_within(1)).to eq(0)
  end

  it "asks for nothing out of sight without a price that moves" do
    open_page
    count_questions
    hasten_timers
    put_page(hidden: true)

    expect(questions_within(1)).to eq(0)
  end

  it "leaves the title alone without a price that moves", :aggregate_failures do
    open_page
    put_page(hidden: true)
    expect(page).to have_title(usual, exact: true)

    publish(live_quote("AAPL", price: 102.5, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago))
    put_page(hidden: false)
    expect(page).to have_css(".live-quote-status", text: "Market closed")
    put_page(hidden: true)
    expect(page).to have_title(usual, exact: true)
  end

  it "doesn't stay on the next page", :aggregate_failures do
    open_page(live_quote("AAPL", price: 102.5))
    put_page(hidden: true)
    expect(page).to have_title("$102.50")
    page.execute_script("Turbo.visit('/articles')")

    expect(page).to have_css("h1", text: "Investing guides")
    expect(page).to have_no_title(/Apple|102/)
  end
end
