# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Live prices whose requests fail", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: 2.days.ago.to_date)
    publish(live_quote("AAPL", price: 102.5))
    page.driver.browser.execute_cdp("Network.enable")
  end

  # Selenium reuses one browser across examples.
  after { network(on: true) }

  def network(on:)
    page.driver.browser.execute_cdp("Network.emulateNetworkConditions", offline: !on, latency: 0, downloadThroughput: -1, uploadThroughput: -1)
  end

  def site(answering:)
    page.execute_script(<<~JS, answering)
      window.answeringFetch ??= window.fetch
      window.fetch = arguments[0] ? window.answeringFetch : async () => new Response("", { status: 503 })
    JS
  end

  # The time to answer passes before the example goes on.
  def ask_again
    page.evaluate_async_script("document.dispatchEvent(new Event('visibilitychange')); setTimeout(arguments[0], 400)")
  end

  def move_to(price)
    travel(1.second)
    publish(live_quote("AAPL", price: price))
  end

  # Until a price has moved, the answer to the page's first request may be on its way.
  def open_and_follow(path, status)
    visit path
    move_to(103)
    ask_again
    expect(page).to have_css("main [data-price]", text: /103[.,]00/).and have_css("main .live-quote-status.is-live", exact_text: status)
  end

  it "says so as soon as the browser has no network, until it has one again", :aggregate_failures do
    open_and_follow("/instruments/AAPL", "Live")

    network(on: false)
    expect(page).to have_css("main .live-quote-status", exact_text: "Not updating").and have_no_css("main .is-live")
    expect(page).to have_css("#announcements", exact_text: "Prices have stopped updating.")
    expect(page).to have_css(".asset-price", text: "$103.00")

    move_to(97.25)
    network(on: true)
    expect(page).to have_css(".asset-price", text: "$97.25").and have_css("main .live-quote-status.is-live", exact_text: "Live")
  end

  it "says so at the second failure of the site, above a list", :aggregate_failures do
    open_and_follow("/fr/instruments", "En direct")

    site(answering: false)
    ask_again
    expect(page).to have_css("thead .is-live", wait: 0)
    ask_again
    expect(page).to have_css("thead .live-quote-status", exact_text: "Non actualisé").and have_no_css(".is-live")

    site(answering: true)
    ask_again
    expect(page).to have_css("thead .is-live", exact_text: "En direct").and have_no_css("tbody .live-quote-status")
  end

  it "has screen readers say so once, however long it lasts", :aggregate_failures do
    open_and_follow("/instruments/AAPL", "Live")
    site(answering: false)
    2.times { ask_again }
    expect(page).to have_css("#announcements", exact_text: "Prices have stopped updating.")

    page.execute_script("document.getElementById('announcements').textContent = ''")
    2.times { ask_again }
    expect(page).to have_css("#announcements", exact_text: "", wait: 0)
  end

  it "has them say it once for two prices that stop together", :aggregate_failures do
    index = create(:index, symbol: "^GSPC", name: "S&P 500")
    seed_asset_values(index, [2.days.ago.to_date, 1.day.ago.to_date]) { { close: 100 } }
    index.refresh_price_cache!
    publish(live_quote("^GSPC"))
    open_and_follow("/instruments/AAPL", "Live")
    expect(page).to have_css(".navbar-index .is-live")
    page.execute_script(<<~JS)
      window.said = []
      new MutationObserver((changes) => window.said.push(...changes.flatMap(({ addedNodes }) => [...addedNodes].map((node) => node.data))))
        .observe(document.getElementById("announcements"), { childList: true })
    JS

    network(on: false)
    expect(page).to have_css(".navbar-index .is-stopped").and have_css("main .is-stopped")
    expect(page).to have_css("#announcements", exact_text: "Prices have stopped updating.")
    expect(page.evaluate_script("window.said")).to eq(["Prices have stopped updating."])
  end

  it "counts only failures in a row", :aggregate_failures do
    open_and_follow("/instruments/AAPL", "Live")

    2.times do
      site(answering: false)
      ask_again
      site(answering: true)
      ask_again
    end
    site(answering: false)
    ask_again
    expect(page).to have_css("main .is-live", wait: 0)
  end

  it "leaves aside an answer that comes after a newer request has failed", :aggregate_failures do
    open_and_follow("/instruments/AAPL", "Live")
    page.execute_script(<<~JS)
      const ask = window.fetch
      window.fetch = async (url, options) => {
        const answer = await ask(url, options)
        window.answered = true
        return new Promise((give, refuse) => {
          options.signal.addEventListener("abort", () => refuse(options.signal.reason))
          setTimeout(() => { window.late = true; give(answer) }, 1000)
        })
      }
    JS
    ask_again
    expect(page.evaluate_script("window.answered")).to be(true)

    network(on: false)
    expect(page).to have_css("main .live-quote-status", exact_text: "Not updating")
    sleep 1.2
    expect(page.evaluate_script("window.late")).to be(true)
    expect(page).to have_css("main .live-quote-status", exact_text: "Not updating", wait: 0)
  end

  it "leaves paused prices alone" do
    open_and_follow("/instruments/AAPL", "Live")
    within("main") { click_on "Pause updates" }
    expect(page).to have_css("main .live-quote-status", exact_text: "Paused")

    network(on: false)
    ask_again
    expect(page).to have_css("main .live-quote-status", exact_text: "Paused", wait: 0)
  ensure
    network(on: true)
    execute_script("localStorage.clear()")
  end
end
