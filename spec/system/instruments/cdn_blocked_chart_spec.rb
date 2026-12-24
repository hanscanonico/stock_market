# frozen_string_literal: true

require "rails_helper"

# cdn.jsdelivr.net is blocked in mainland China: assets must be self-hosted, and a missing
# Chart.js must degrade to a warning rather than a blank canvas.
RSpec.describe "Instrument page front-end dependencies", :js do
  let!(:index) do
    create(:index, symbol: "^TWII", name: "TSEC weighted index", currency: "TWD")
  end
  let(:user) { create(:user) }
  let(:injected_script_ids) { [] }

  before do
    driven_by(:selenium_chrome_headless)

    60.times do |i|
      base = 17_000 + (Math.sin(i / 6.0) * 400)
      create(:stock_value, asset: index, date: (60 - i).days.ago.to_date,
                           open: base - 20, high: base + 60, low: base - 60, close: base)
    end

    login_as(user, scope: :user)
    page.driver.browser.execute_cdp("Network.enable")

    accept_cookie_consent
  end

  # Selenium reuses one browser across examples — clear blocked URLs and injected
  # scripts here or they leak into every later chart spec.
  after do
    browser = page.driver.browser
    browser.execute_cdp("Network.setBlockedURLs", urls: [])
    injected_script_ids.each do |id|
      browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: id)
    end
    browser.execute_cdp("Network.disable")
  end

  def block_urls(*patterns)
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: patterns)
  end

  # Counts painted pixels: a canvas can be present and sized yet blank — the bug.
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
      visit instrument_path(symbol: index.symbol)

      expect(page).to have_css(".chart-body canvas", wait: 10)

      expect(page.evaluate_script("typeof window.Chart")).to eq("function")
      expect(wait_for_painted_pixels(".chart-body canvas")).to be > 1000

      # tom-select swaps the <select> for .ts-wrapper only if its module loaded.
      open_chart_settings
      expect(page).to have_css(".ts-wrapper", wait: 10)
    end
  end

  context "with cdn.jsdelivr.net reachable" do
    it "still sources chart.js and tom-select from the asset pipeline", :aggregate_failures do
      visit instrument_path(symbol: index.symbol)

      open_chart_settings
      expect(page).to have_css(".ts-wrapper", wait: 10)
      expect(wait_for_painted_pixels(".chart-body canvas")).to be > 1000

      sources = page.evaluate_script(<<~JS)
        ["chart.js", "tom-select"].reduce((acc, lib) => {
          const scripts = performance.getEntriesByType("resource")
            .filter((r) => r.name.includes(lib) && r.name.endsWith(".js"))
          acc[lib] = {
            self_hosted: scripts.filter((r) => r.name.includes("/assets/")).length,
            cdn: scripts.filter((r) => r.name.includes("cdn.jsdelivr.net")).length
          }
          return acc
        }, {})
      JS

      expect(sources["chart.js"]["self_hosted"]).to be_positive
      expect(sources["chart.js"]["cdn"]).to eq(0)
      expect(sources["tom-select"]["self_hosted"]).to be_positive
      expect(sources["tom-select"]["cdn"]).to eq(0)
    end
  end

  context "with Chart.js itself failing to load" do
    before do
      block_urls("*/assets/chart.js*")
      capture_console
    end

    it "warns and leaves the rest of the page working instead of throwing", :aggregate_failures do
      visit instrument_path(symbol: index.symbol)

      # The rest of the page still boots — Stimulus is not taken down with the chart.
      open_chart_settings
      expect(page).to have_css(".ts-wrapper", wait: 10)

      # The guard warns instead of throwing an uncaught TypeError from createChart.
      messages = wait_for_log_message(/stock-chart: Chart.js failed to load/)
      expect(messages).to include(a_string_matching(/stock-chart: Chart.js failed to load/))
      expect(messages).not_to include(a_string_matching(/TypeError|is not a constructor/))
    end

    it "says so on a page whose chart comes with its data" do
      visit investment_simulations_path(asset_symbol: index.symbol, amount: 100, frequency: "monthly",
                                        start_date: 50.days.ago.to_date, end_date: Date.current)

      expect(page).to have_css(".simulation-chart-card .chart-status.is-error",
                               text: I18n.t("shared.chart.load_failed"), wait: 10)
    end
  end

  # Hook the console in-page (before any app script) rather than via a driver-wide
  # logging capability, which selenium_chrome_headless doesn't expose here.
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
    injected_script_ids << result["identifier"]
  end

  def browser_log_messages
    page.evaluate_script("window.__consoleLog || []")
  end

  def wait_for_log_message(pattern)
    page.document.synchronize(10) do
      messages = browser_log_messages
      raise Capybara::ExpectationNotMet, "no console message matching #{pattern}" if messages.grep(pattern).empty?

      messages
    end
  end
end
