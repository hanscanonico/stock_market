# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument price chart loading", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:injected_script_ids) { [] }
  let(:dates) { (25.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60) }

  before do
    driven_by(:selenium_chrome_headless)
    seed_asset_values(stock, dates) do |_date, i|
      { close: 150.0 + (i % 10), open: 149.0, high: 155.0 + (i % 10), low: 145.0 + (i % 10) }
    end
    login_as(user, scope: :user)
  end

  # Selenium reuses one browser across examples, so injected scripts and blocked URLs must not leak.
  after do
    browser = page.driver.browser
    injected_script_ids.each { |id| browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: id) }
    browser.execute_cdp("Network.setBlockedURLs", urls: [])
    browser.execute_cdp("Network.disable")
  end

  def price_chart
    page.evaluate_script(<<~JS)
      (() => {
        const chart = window.Chart?.getChart(document.querySelector(".chart-body canvas"))
        return chart ? { labels: chart.data.labels.length, datasets: chart.data.datasets.map((d) => d.label) } : null
      })()
    JS
  end

  def pane_labels(pane)
    page.evaluate_script(<<~JS)
      window.Chart.getChart(document.querySelector(".#{pane}-pane canvas"))?.data.labels.length ?? null
    JS
  end

  def delay_chart_data(milliseconds)
    injected_script_ids << page.driver.browser.execute_cdp(
      "Page.addScriptToEvaluateOnNewDocument",
      source: <<~JS
        const fetchNow = window.fetch.bind(window)
        window.fetch = (input, init) => String(input).endsWith("/chart")
          ? new Promise((resolve) => setTimeout(resolve, #{milliseconds})).then(() => fetchNow(input, init))
          : fetchNow(input, init)
      JS
    )["identifier"]
  end

  it "shows a loading status until the series arrives, then draws it", :aggregate_failures do
    delay_chart_data(1500)
    visit instrument_path(symbol: stock.symbol)

    expect(page).to have_css(".chart-status", text: I18n.t("shared.chart.loading"))
    expect(page).to have_no_css(".chart-status", wait: 10)
    expect(price_chart).to eq("labels" => 60, "datasets" => ["Apple Inc."])
  end

  context "with indicators that load before the series" do
    it "still overlays them and aligns their panes with the price chart", :aggregate_failures do
      delay_chart_data(1500)
      visit instrument_path(symbol: stock.symbol, sma_periods: [20], rsi_periods: [14])

      expect(page).to have_css(".rsi-pane:not([hidden]) canvas", wait: 10)
      expect(pane_labels("rsi")).to eq(60)
      expect(price_chart["datasets"]).to include("Apple Inc.", a_string_starting_with("SMA"))
    end
  end

  context "with the chart request failing" do
    it "replaces the loading status with an error message" do
      page.driver.browser.execute_cdp("Network.enable")
      page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: ["*/instruments/AAPL/chart"])
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_css(".chart-status.is-error", text: I18n.t("shared.chart.load_failed"), wait: 10)
    end
  end
end
