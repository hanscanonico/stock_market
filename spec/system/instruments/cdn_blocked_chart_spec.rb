# frozen_string_literal: true

require "rails_helper"

# Reproduces the reported mainland-China failure: cdn.jsdelivr.net lost its ICP
# license and is throttled/blocked there, so every request to it fails. The
# instrument page must still render its price chart and symbol dropdown from
# self-hosted assets, and must degrade gracefully rather than blank the canvas
# if Chart.js is unavailable for any other reason.
RSpec.describe "Instrument page front-end dependencies", type: :system, js: true do
  let!(:index) do
    create(:index, symbol: "^TWII", name: "TSEC weighted index", currency: "TWD")
  end
  let(:user) { create(:user) }

  before do
    driven_by(:selenium_chrome_headless)

    60.times do |i|
      base = 17_000 + (Math.sin(i / 6.0) * 400)
      create(:stock_value, asset: index, date: (60 - i).days.ago.to_date,
                           open: base - 20, high: base + 60, low: base - 60, close: base)
    end

    login_as(user, scope: :user)
    page.driver.browser.execute_cdp("Network.enable")

    visit "/"
    page.execute_script("localStorage.setItem('cookie_consent', 'accepted')")
  end

  # Selenium reuses one browser across examples, so blocked URLs and injected
  # scripts outlive this spec unless they are explicitly cleared — leaving them
  # set would blank the chart for every later chart spec in the same run.
  after do
    browser = page.driver.browser
    browser.execute_cdp("Network.setBlockedURLs", urls: [])
    browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: @console_script_id) if @console_script_id
    browser.execute_cdp("Network.disable")
  end

  def block_urls(*patterns)
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: patterns)
  end

  # Counts non-transparent pixels the chart actually painted. A canvas element
  # can be present and correctly sized while being completely blank, which is
  # exactly what the reported bug looked like.
  def painted_pixels(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const c = document.querySelector("#{selector}")
        if (!c) return -1
        const d = c.getContext("2d").getImageData(0, 0, c.width, c.height).data
        let n = 0
        for (let i = 3; i < d.length; i += 4) if (d[i] !== 0) n++
        return n
      })()
    JS
  end

  def wait_for_painted_pixels(selector)
    pixels = 0
    Timeout.timeout(10) do
      loop do
        pixels = painted_pixels(selector).to_i
        break if pixels.positive?

        sleep 0.2
      end
    end
    pixels
  rescue Timeout::Error
    pixels
  end

  context "with cdn.jsdelivr.net unreachable" do
    before { block_urls("*cdn.jsdelivr.net*") }

    it "still paints the price chart and initialises the symbol dropdown", :aggregate_failures do
      visit instrument_path(symbol: ERB::Util.url_encode(index.symbol))

      expect(page).to have_css(".chart-body canvas", wait: 10)

      # Chart.js resolves from vendor/javascript, so the global must exist and
      # the canvas must have real pixels on it.
      expect(page.evaluate_script("typeof window.Chart")).to eq("function")
      expect(wait_for_painted_pixels(".chart-body canvas")).to be > 1000

      # tom-select is self-hosted too: it replaces the plain <select> with its
      # own wrapper, which only happens if the module loaded.
      expect(page).to have_css(".ts-wrapper", wait: 10)

      # Nothing from the CDN was actually reachable during this run.
      expect(page.evaluate_script(<<~JS)).to eq(0)
        performance.getEntriesByType("resource")
          .filter((r) => r.name.includes("cdn.jsdelivr.net") && r.responseStatus === 200).length
      JS

      screenshot("cdn-blocked-chart")
    end
  end

  context "with Chart.js itself failing to load" do
    before do
      block_urls("*/assets/chart.js*")
      capture_console
    end

    it "warns and leaves the rest of the page working instead of throwing", :aggregate_failures do
      visit instrument_path(symbol: ERB::Util.url_encode(index.symbol))

      # The rest of the page still boots — Stimulus is not taken down with the
      # chart.
      expect(page).to have_css(".ts-wrapper", wait: 10)

      # The guard reports the missing dependency instead of letting the failed
      # import surface as an uncaught TypeError from createChart/the zoom plugin.
      messages = browser_log_messages
      expect(messages).to include(a_string_matching(/stock-chart: Chart.js failed to load/))
      expect(messages).not_to include(a_string_matching(/TypeError|is not a constructor/))
    end
  end

  # Chrome's `logs.get(:browser)` needs a driver-wide logging capability, so hook
  # the console in-page instead: this runs before any app script on every
  # document, capturing warnings and uncaught errors for later assertion.
  def capture_console
    result = page.driver.browser.execute_cdp(
      "Page.addScriptToEvaluateOnNewDocument",
      source: <<~JS
        window.__consoleLog = []
        const warn = console.warn
        console.warn = (...args) => { window.__consoleLog.push(args.join(" ")); warn(...args) }
        const error = console.error
        console.error = (...args) => { window.__consoleLog.push(args.join(" ")); error(...args) }
        window.addEventListener("error", (e) => window.__consoleLog.push(String(e.message)))
        window.addEventListener("unhandledrejection", (e) => window.__consoleLog.push(String(e.reason)))
      JS
    )
    @console_script_id = result["identifier"]
  end

  def browser_log_messages
    page.evaluate_script("window.__consoleLog || []")
  end

  # "Blank chart" is a visual symptom, so leave a picture of the rendered chart
  # behind in tmp/ for anyone re-checking this regression by hand.
  def screenshot(label)
    page.execute_script('document.querySelector(".chart-body").scrollIntoView({ block: "center" })')
    sleep 0.5
    page.save_screenshot(Rails.root.join("tmp", "#{label}.png"))
  end
end
