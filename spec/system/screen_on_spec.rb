# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Keeping the screen on beside live prices", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:quirk) { "" }

  # A device whose locks can be counted, taken back and turned down.
  let!(:device) do
    page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)["identifier"]
      window.locks = []
      window.requests = []
      const wakeLock = {
        async request() {
          if (window.takesTime) await new Promise((grant, refuse) => { window.requests.push({ grant, refuse }) })
          if (window.refusesLocks) throw new DOMException("refused", "NotAllowedError")
          const lock = new EventTarget()
          lock.release = async () => {
            if (lock.released) return
            lock.released = true
            lock.dispatchEvent(new Event("release"))
          }
          window.locks.push(lock)
          return lock
        }
      }
      Object.defineProperty(navigator, "wakeLock", { value: wakeLock, configurable: true })
      #{quirk}
    JS
  end

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: 2.days.ago.to_date)
    publish(live_quote("AAPL", price: 102.5))
  end

  after { page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: device) }

  def locks_held = page.evaluate_script("window.locks.filter((lock) => !lock.released).length")

  def come_back_to_the_page = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  def put_out_of_sight(hidden)
    page.execute_script(<<~JS, hidden)
      Object.defineProperty(document, "hidden", { value: arguments[0], configurable: true })
      if (arguments[0]) window.locks.forEach((lock) => lock.release())
      document.dispatchEvent(new Event("visibilitychange"))
    JS
  end

  it "holds the screen until the reader lets it sleep", :aggregate_failures do
    visit instrument_path("AAPL")
    expect(page).to have_button("Keep screen on", count: 1)
    expect(locks_held).to eq(0)

    click_on "Keep screen on"
    expect(page).to have_button("Let screen sleep")
    expect(locks_held).to eq(1)

    click_on "Let screen sleep"
    expect(page).to have_button("Keep screen on")
    expect(locks_held).to eq(0)
  end

  it "keeps its choice through a new price", :aggregate_failures do
    visit instrument_path("AAPL")
    click_on "Keep screen on"
    expect(page).to have_button("Let screen sleep")

    travel(1.second)
    publish(live_quote("AAPL", price: 97.25))
    come_back_to_the_page
    expect(page).to have_css(".asset-price", text: "$97.25").and have_button("Let screen sleep")
    expect(locks_held).to eq(1)
  end

  it "takes the screen back once the tab is in sight again", :aggregate_failures do
    visit instrument_path("AAPL")
    click_on "Keep screen on"
    expect(page).to have_button("Let screen sleep")

    put_out_of_sight(true)
    expect(locks_held).to eq(0)
    put_out_of_sight(false)
    expect(page).to have_button("Let screen sleep")
    expect(locks_held).to eq(1)
  end

  it "follows the reader to the next page with live prices, and lets go on the others", :aggregate_failures do
    visit instrument_path("AAPL")
    click_on "Keep screen on"
    expect(page).to have_button("Let screen sleep")

    page.execute_script("Turbo.visit('/articles')")
    expect(page).to have_current_path("/articles").and have_no_button("Let screen sleep")
    expect(locks_held).to eq(0)

    page.execute_script("Turbo.visit('/fr/instruments/AAPL')")
    expect(page).to have_button("Laisser l'écran s'éteindre")
    expect(locks_held).to eq(1)
  end

  it "lets the screen sleep once the price has stopped moving, and holds it again at the next opening", :aggregate_failures do
    visit instrument_path("AAPL")
    click_on "Keep screen on"
    expect(page).to have_button("Let screen sleep")

    travel(1.hour)
    publish(live_quote("AAPL", price: 101.75, at: 40.minutes.ago, opens_at: 3.hours.ago, closes_at: 40.minutes.ago))
    come_back_to_the_page
    expect(page).to have_css(".live-quote-status", exact_text: "Market closed").and have_no_css(".screen-on")
    expect(locks_held).to eq(0)

    publish(live_quote("AAPL", price: 103.5))
    come_back_to_the_page
    expect(page).to have_css(".live-quote-status", exact_text: "Live").and have_button("Let screen sleep")
    expect(locks_held).to eq(1)
  end

  it "offers the screen again once the device has taken it back", :aggregate_failures do
    visit instrument_path("AAPL")
    click_on "Keep screen on"
    expect(page).to have_button("Let screen sleep")

    page.execute_script("window.locks[0].release()")
    expect(page).to have_button("Keep screen on")
  end

  context "with a device that refuses" do
    let(:quirk) { "window.refusesLocks = true" }

    it "says so, and tries again at the next press", :aggregate_failures do
      visit instrument_path("AAPL")
      click_on "Keep screen on"
      expect(page).to have_button("Your device won't keep the screen on. Try again")

      page.execute_script("window.refusesLocks = false")
      click_on "Your device won't keep the screen on. Try again"
      expect(page).to have_button("Let screen sleep")
      expect(locks_held).to eq(1)
    end
  end

  context "with a device that takes a moment to answer" do
    let(:quirk) { "window.takesTime = true" }

    def press(times, answers:)
      page.evaluate_async_script(<<~JS, times)
        const button = document.querySelector(".screen-on")
        for (let i = 0; i < arguments[0]; i++) button.click()
        #{answers}
        setTimeout(arguments[1], 100)
      JS
    end

    it "takes a second press for a change of mind, not for a refusal", :aggregate_failures do
      visit instrument_path("AAPL")
      expect(page).to have_button("Keep screen on")

      press(2, answers: "requests[0].grant()")
      expect(find(".screen-on").text).to eq("Keep screen on")
      expect(locks_held).to eq(0)
    end

    it "goes by the lock it has, whatever comes of an earlier request", :aggregate_failures do
      visit instrument_path("AAPL")
      expect(page).to have_button("Keep screen on")

      press(3, answers: "requests[1].grant(); setTimeout(() => requests[0].refuse(new Error('refused')), 20)")
      expect(find(".screen-on").text).to eq("Let screen sleep")
      expect(locks_held).to eq(1)
    end

    context "when it refuses after that" do
      let(:quirk) { "window.takesTime = true; window.refusesLocks = true" }

      it "says nothing of a refusal that no longer matters" do
        visit instrument_path("AAPL")
        expect(page).to have_button("Keep screen on")

        press(2, answers: "requests[0].grant()")
        expect(find(".screen-on").text).to eq("Keep screen on")
      end
    end
  end

  context "with a browser that can't do it" do
    let(:quirk) { "delete Navigator.prototype.wakeLock; delete navigator.wakeLock" }

    it "leaves the button out" do
      visit instrument_path("AAPL")
      expect(page).to have_css(".live-quote-status", exact_text: "Live").and have_no_button("Keep screen on")
    end
  end

  it "stands once on a page, beside its prices" do
    visit instrument_path("AAPL")
    expect(page).to have_css("main .screen-on", count: 1).and have_no_css("footer .screen-on", visible: :all)
  end
end
