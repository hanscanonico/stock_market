# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Instrument price chart loading", :js do
  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:injected_script_ids) { [] }
  let(:dates) { (25.weeks.ago.to_date..Time.zone.today).select { |d| d.wday.between?(1, 5) }.last(60) }

  before do
    stub_const("Assets::ShowPage::DAYS_IN_PAGE", 0)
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
      window.Chart.getChart(document.querySelector("#indicator_#{pane} canvas"))?.data.labels.length ?? null
    JS
  end

  def run_first_on_each_page(source)
    injected_script_ids << page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source:)["identifier"]
  end

  def delay_chart_data(milliseconds)
    run_first_on_each_page(<<~JS)
      const fetchNow = window.fetch.bind(window)
      window.fetch = (input, init) => String(input).endsWith("/chart")
        ? new Promise((resolve) => setTimeout(resolve, #{milliseconds})).then(() => fetchNow(input, init))
        : fetchNow(input, init)
    JS
  end

  def start_after_an_indicator(late)
    run_first_on_each_page(<<~JS)
      let stimulus
      Object.defineProperty(window, "Stimulus", { get: () => stimulus, set: (application) => {
        stimulus = application
        const register = application.register.bind(application)
        application.register = (name, controller) => {
          if (name !== "#{late}") return register(name, controller)
          const waiting = setInterval(() => {
            if (!application.router.contexts.some(({ identifier }) => identifier === "indicator")) return
            clearInterval(waiting)
            register(name, controller)
          }, 10)
        }
      } })
    JS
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

      expect(page).to have_drawn_pane("rsi")
      expect(pane_labels("rsi")).to eq(60)
      expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20")
    end
  end

  context "with an indicator that starts before the chart" do
    it "draws its line, and the ones chosen next", :aggregate_failures do
      start_after_an_indicator("stock-chart")
      visit instrument_path(symbol: stock.symbol, sma_periods: [20])
      expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20")

      find(".indicator-chip", text: "50").click
      expect(page).to draw_price_chart_datasets("Apple Inc.", "SMA 20", "SMA 50")
    end
  end

  context "with an indicator that starts before its pane" do
    it "draws the pane all the same" do
      start_after_an_indicator("paned-indicator-chart")
      visit instrument_path(symbol: stock.symbol, rsi_periods: [14])

      expect(page).to have_drawn_pane("rsi")
    end
  end

  context "with the chart request failing" do
    def block_chart_requests
      page.driver.browser.execute_cdp("Network.enable")
      page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: ["*/instruments/AAPL/chart"])
    end

    def leave_and_come_back
      wait_for_turbo { within(".footer-nav") { click_link I18n.t("footer.support") } }
      yield
      wait_for_turbo { page.go_back }
    end

    it "shows the status again on each way back to the page", :aggregate_failures do
      visit instrument_path(symbol: stock.symbol)
      expect(page).to have_no_css(".chart-status", wait: 10)

      leave_and_come_back { block_chart_requests }
      expect(page).to have_css(".chart-status.is-error", text: I18n.t("shared.chart.load_failed"), wait: 10)

      leave_and_come_back { page.execute_script("window.fetch = () => new Promise(() => {})") }
      expect(page).to have_css(".chart-status:not(.is-error)", text: I18n.t("shared.chart.loading"))
    end

    it "hides an indicator's drawing on the way back, as it has no chart to line up with", :aggregate_failures do
      visit instrument_path(symbol: stock.symbol, rsi_periods: [14])
      expect(page).to have_drawn_pane("rsi")

      leave_and_come_back { block_chart_requests }
      expect(page).to have_css(".chart-status.is-error", wait: 10)
      expect(page).to have_css("#indicator_rsi .indicator-chip").and have_no_css("#indicator_rsi canvas")
    end

    it "forgets on the way back that the chart was zoomed", :aggregate_failures do
      visit instrument_path(symbol: stock.symbol)
      price_chart_id
      read_price_chart("[chart.zoomScale('x', { min: 10, max: 40 }), chart.options.plugins.zoom.zoom.onZoomComplete()]")
      expect(page).to have_button("Reset zoom")

      leave_and_come_back { block_chart_requests }
      expect(page).to have_css(".chart-status.is-error", wait: 10).and have_no_button("Reset zoom")
    end

    it "replaces the loading status with an error message" do
      block_chart_requests
      visit instrument_path(symbol: stock.symbol)

      expect(page).to have_css(".chart-status.is-error", text: I18n.t("shared.chart.load_failed"), wait: 10)
    end
  end
end
