# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A price chart in candles", :js do
  include ActiveSupport::Testing::TimeHelpers

  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD") }

  # Up by one a day, with days that close two above or under where they opened, by turns.
  before do
    travel_to(Time.utc(2026, 12, 24, 17))
    days = (Date.new(2021, 12, 1)..Date.new(2026, 12, 23)).select(&:on_weekday?)
    seed_asset_values(apple, days) { |_date, i| { open: 100.0 + i, close: 100.0 + i + (i.even? ? 2 : -2), low: 95.0 + i, high: 105.0 + i } }
  end

  after do
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: [])
    clear_emulated_width
  end

  def open_candles(**choices)
    visit instrument_path("AAPL", **choices)
    price_chart_id
    click_button "Candles"
    expect(page).to have_css(".chart-caption", text: "Each candle covers")
  end

  def span = read_price_chart("chart.candles?.span ?? null")

  # Holds the answers whose address has these words back, until the browser is told to let them go.
  def hold_back(words)
    script = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: <<~JS)
      const fetchNow = window.fetch.bind(window)
      const held = new Promise((resolve) => { window.letGo = resolve })
      window.fetch = (address, options) => String(address).includes("#{words}") ? held.then(() => fetchNow(address, options)) : fetchNow(address, options)
    JS
    yield
  ensure
    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: script["identifier"])
  end

  # In the middle of the bodies of the last three candles but one: [red, green, blue, alpha].
  def body_colors
    read_price_chart(<<~JS)
      chart.candles.list.slice(-4, -1).map(({ from, open, close }) => {
        const { ctx, currentDevicePixelRatio: ratio, scales: { x, y } } = chart
        const middle = [x.getPixelForValue(from), y.getPixelForValue((open + close) / 2)].map((pixel) => Math.round(pixel * ratio))
        return [...ctx.getImageData(...middle, 1, 1).data]
      })
    JS
  end

  it "are hollow for a rise, solid for a fall, and drawn whole at both ends", :aggregate_failures do
    open_candles(range: "1m")

    expect(body_colors).to eq([[169, 50, 38, 255], [0, 0, 0, 0], [169, 50, 38, 255]])
    expect(read_price_chart("chart.width - chart.scales.x.getPixelForValue(chart.data.labels.length - 1)")).to be >= 7
    lowest, highest = read_price_chart("[Math.min(...chart.candles.list.map(({ low }) => low)), Math.max(...chart.candles.list.map(({ high }) => high))]")
    expect(read_price_chart("[chart.scales.y.min, chart.scales.y.max]")).to match([be < lowest, be > highest])
  end

  it "cover as many days as leaves them room, and say so", :aggregate_failures do
    { "1m" => "day", "5y" => "week" }.each do |range, covered|
      open_candles(range: range)
      expect(page).to have_css(".chart-caption", text: "Each candle covers a #{covered}: hollow if it closed higher than it opened, solid if lower.")
    end

    read_price_chart("chart.zoomScale('x', { min: 1000, max: 1100 })")
    expect(page).to have_css(".chart-caption", text: "Each candle covers a day")

    seed_asset_values(create(:index, symbol: "^GSPC", name: "S&P 500"), (1927..2026).map { |year| Date.new(year, 12, 20) })
    emulate_width(390)
    [["AAPL", "6m", "week"], ["AAPL", "5y", "month"], ["^GSPC", "all", "decade"]].each do |symbol, range, covered|
      visit instrument_path(symbol, range: range)
      expect(page).to have_css(".chart-caption", text: "Each candle covers a #{covered}")
      expect(page_overflow).to eq(0)
    end
  end

  it "keep whole weeks at both ends of a zoomed chart" do
    open_candles(range: "5y")
    read_price_chart("chart.zoomScale('x', { min: chart.data.labels.indexOf('2023-06-14'), max: chart.data.labels.indexOf('2026-03-12') })")

    ends = read_price_chart("chart.candles.list.map(({ from, to }) => [from, to].map((day) => new Date(chart.data.labels[day]).getUTCDay()))")
    expect(ends.uniq).to eq([[1, 5]])
  end

  it "give the prices of all their days under the pointer", :aggregate_failures do
    open_candles(range: "1m")
    expect(under_the_pointer("2026-12-22")).to eq(["Tue, Dec 22, 2026", "Open: $1,419.00", "High: $1,424.00", "Low: $1,414.00", "Close: $1,417.00"])

    open_candles(range: "5y")
    expect(under_the_pointer("2026-12-16")).to eq(["Dec 14 – 18, 2026", "Open: $1,413.00", "High: $1,422.00", "Low: $1,408.00", "Close: $1,415.00"])
  end

  it "come with their indicators' values at the close" do
    open_candles(range: "5y", sma_periods: [20])
    expect(page).to draw_price_chart_datasets("Apple", "SMA 20")

    expect(under_the_pointer("2026-12-16").last(2)).to eq(["Close: $1,415.00", "SMA 20: $1,407.50"])
  end

  it "leave a day at the edge of a zoomed chart its own prices, if its week is mostly outside", :aggregate_failures do
    open_candles(range: "5y", sma_periods: [20])
    expect(page).to draw_price_chart_datasets("Apple", "SMA 20")
    read_price_chart("chart.zoomScale('x', { min: chart.data.labels.indexOf('2024-06-14'), max: chart.data.labels.indexOf('2025-08-01') })")

    expect(under_the_pointer("2024-06-14")).to eq(["Fri, Jun 14, 2024", "Apple: $764.00", "SMA 20: $752.50"])
  end

  it "lead to the guide" do
    open_candles(range: "1m")
    click_link "How to read candles"

    expect(page).to have_css("h1", text: "How to Read Stock Charts")
  end

  it "come once they are here, if chosen before the chart is", :aggregate_failures do
    hold_back("/chart") do
      visit instrument_path("AAPL", range: "5y")
      expect(page).to have_css(".chart-status", text: "Loading chart")
      click_button "Candles"
      page.execute_script("window.letGo()")

      expect(page).to have_css(".chart-caption", text: "Each candle covers a week").and have_no_css(".chart-status")
    end
  end

  it "stay on the next page, until the line is chosen again", :aggregate_failures do
    open_candles(range: "1m")
    find(".returns-cell", text: "3M").click
    expect(page).to have_css(".returns-cell[aria-current]", text: "3M").and have_css("button[aria-pressed=true]", text: "Candles", count: 1)
    eventually(eq("day")) { span }

    click_button "Line"
    expect(page).to have_no_link("How to read candles")
    expect(span).to be_nil
    expect(under_the_pointer("2026-12-22")).to eq(["Tue, Dec 22, 2026", "Apple: $1,417.00"])

    visit instrument_path("AAPL")
    price_chart_id
    expect(page).to have_css("button[aria-pressed=true]", text: "Line", count: 1)
  end

  it "keep the indicators over and under them", :aggregate_failures do
    open_candles(range: "1m", sma_periods: [20], rsi_periods: [14])

    expect(page).to draw_price_chart_datasets("Apple", "SMA 20").and have_drawn_pane("rsi")
    expect(under_the_pointer("2026-12-22").last).to start_with("SMA 20: $1,")
    pane = 'window.Chart.getChart(document.querySelector("#indicator_rsi canvas"))'
    eventually(eq([0, 0])) do
      page.evaluate_script("((pane, price) => ['left', 'right'].map((side) => Math.round(pane.chartArea[side] - price.chartArea[side])))(#{pane}, #{PriceChartDatasets::CHART_JS})")
    end
  end

  it "are for one asset at a time", :aggregate_failures do
    open_candles(range: "1m")
    seed_asset_values(create(:stock, symbol: "MSFT", name: "Microsoft"), [Date.new(2026, 12, 21), Date.new(2026, 12, 22)])
    visit instrument_path("AAPL", compare_with: "MSFT")

    expect(page).to draw_price_chart_datasets("Apple", "Microsoft")
    expect(page).to have_no_button("Candles")
    expect(span).to be_nil
  end

  it "are there for an asset that has no day to share with the other" do
    seed_asset_values(create(:stock, symbol: "MSFT", name: "Microsoft"), [Date.new(2010, 12, 21)])
    open_candles(range: "1m", compare_with: "MSFT")

    expect(under_the_pointer("2026-12-22").second).to eq("Open: $1,419.00")
  end

  it "leave the line if they don't come, on the next page too", :aggregate_failures do
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: ["*candles=1*"])
    visit instrument_path("AAPL", range: "1m")
    price_chart_id
    click_button "Candles"

    2.times do
      expect(page).to have_css(".chart-caption [role=status]", text: "The candles could not be loaded. Try again.")
      expect(page).to have_css("button[aria-pressed=true]", text: "Line", count: 1).and have_no_link("How to read candles")
      expect(under_the_pointer("2026-12-22")).to eq(["Tue, Dec 22, 2026", "Apple: $1,417.00"])
      visit instrument_path("AAPL", range: "1m")
      price_chart_id
    end
  end

  it "say nothing more to a visitor who went back to the line", :aggregate_failures do
    visit instrument_path("AAPL", range: "1m")
    price_chart_id
    page.execute_script("window.fetch = () => new Promise((_, reject) => { window.refuse = reject })")
    click_button "Candles"
    expect(page).to have_css(".chart-caption [role=status]", text: "Loading the candles…")

    click_button "Line"
    page.execute_script("window.refuse(new Error('Offline'))")
    expect(page).to have_no_css(".chart-caption [role=status]", text: /candles/)
  end

  it "write the first of a month, and a colon, as French does", :aggregate_failures do
    visit instrument_path("AAPL", locale: :fr, range: "5y")
    price_chart_id
    click_button "Chandeliers"
    expect(page).to have_css(".chart-caption", text: "Chaque chandelier couvre une semaine")

    weeks = ["2026-06-03", "2026-04-29"].map { under_the_pointer(it).first }
    expect(weeks).to eq(["1er–5 juin 2026", "27 avr. – 1er mai 2026"])
    expect(under_the_pointer("2026-06-03").second).to start_with("Ouverture\u00A0: ")
  end

  context "with a day in progress" do
    include_context "with live quotes"

    it "draw what the day has, which is no opening price", :aggregate_failures do
      publish(live_quote("AAPL", price: 1430.0, low: 1410.0, high: 1435.0, previous_close: 1422.0))
      open_candles(range: "1m")
      expect(under_the_pointer("2026-12-24")).to eq(["Thu, Dec 24, 2026, day in progress", "High: $1,435.00", "Low: $1,410.00", "Price: $1,430.00"])

      travel(1.second)
      publish(live_quote("AAPL", price: 1440.0, low: 1410.0, high: 1440.0, previous_close: 1422.0))
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      eventually(include("High: $1,440.00", "Price: $1,440.00")) { under_the_pointer("2026-12-24") }

      visit instrument_path("AAPL", range: "5y")
      price_chart_id
      eventually(eq(["Dec 21 – 24, 2026, day in progress", "Open: $1,418.00", "High: $1,440.00", "Low: $1,410.00", "Price: $1,440.00"])) do
        under_the_pointer("2026-12-22")
      end
    end

    it "leave out the range of the day while it isn't known", :aggregate_failures do
      publish(live_quote("AAPL", price: 1430.0, previous_close: 1422.0))
      open_candles(range: "1m")
      expect(under_the_pointer("2026-12-24")).to eq(["Thu, Dec 24, 2026, day in progress", "Price: $1,430.00"])

      visit instrument_path("AAPL", range: "5y")
      price_chart_id
      eventually(eq(["Dec 21 – 24, 2026, day in progress", "Open: $1,418.00", "Price: $1,430.00"])) { under_the_pointer("2026-12-22") }
    end
  end
end
