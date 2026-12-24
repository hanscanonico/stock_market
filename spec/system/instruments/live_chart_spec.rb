# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The chart of daily closes and the live price", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD") }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(apple, (Date.new(2026, 11, 1)..Date.new(2026, 12, 22)).to_a) { |_date, i| { close: 100.0 + (i % 3) } }
    apple.refresh_price_cache!
  end

  def block(*urls)
    page.driver.browser.execute_cdp("Network.enable")
    page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: urls)
  end

  def refresh = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  # What a chart ends with: its last two days, the last price, the color of its line and its number of days in view.
  def chart(canvas = ".chart-body canvas")
    page.evaluate_script(<<~JS)
      (() => {
        const chart = window.Chart?.getChart(document.querySelector("#{canvas}"))
        if (!chart) return null
        const { labels, datasets } = chart.data
        const { min, max } = chart.scales.x
        return { days: labels.slice(-2), price: Number(datasets[0].data[labels.length - 1]), color: datasets[0].borderColor, shown: max - min + 1 }
      })()
    JS
  end

  def name_under_the_pointer(day)
    page.evaluate_script(<<~JS)
      (() => {
        const { tooltip } = window.Chart.getChart(document.querySelector(".chart-body canvas"))
        tooltip.setActiveElements([{ datasetIndex: 0, index: #{day} }], { x: 0, y: 0 })
        return tooltip.title
      })()
    JS
  end

  def expect_chart(canvas = ".chart-body canvas", **figures)
    Selenium::WebDriver::Wait.new(timeout: 5).until { figures.stringify_keys <= chart(canvas).to_h }
  rescue Selenium::WebDriver::Error::TimeoutError
    expect(chart(canvas)).to include(figures.stringify_keys)
  end

  it "goes on to the price of the moment, then moves with it", :aggregate_failures do
    visit instrument_path("AAPL")
    expect_chart(days: %w[2026-12-21 2026-12-22], shown: 52, color: "rgb(14, 92, 58)")

    publish(live_quote("AAPL", price: 104.5))
    refresh
    expect_chart(days: %w[2026-12-22 2026-12-23], price: 104.5, shown: 53, color: "rgb(14, 92, 58)")
    expect([51, 52].map { |day| name_under_the_pointer(day) }).to eq([["2026-12-22"], ["2026-12-23, day in progress"]])

    travel(1.second)
    publish(live_quote("AAPL", price: 97.25))
    refresh
    expect_chart(days: %w[2026-12-22 2026-12-23], price: 97.25, shown: 53, color: "rgb(169, 50, 38)")
  end

  it "is drawn with it if the price was there first, and adds the next day to a page left open", :aggregate_failures do
    publish(live_quote("AAPL", price: 104.5))
    block("*/live-quote*")
    visit instrument_path("AAPL")
    expect_chart(days: %w[2026-12-22 2026-12-23], price: 104.5, shown: 53)
    block

    travel(1.day)
    publish(live_quote("AAPL", price: 104.5))
    refresh
    expect_chart(days: %w[2026-12-23 2026-12-24], price: 104.5, shown: 54)
  end

  it "redraws a very long history once a minute at most", :aggregate_failures do
    seed_asset_values(apple, (Date.new(2012, 12, 1)..Date.new(2026, 10, 31)).to_a) { { close: 50.0 } }
    visit instrument_path("AAPL", range: "all")
    expect_chart(shown: 5135)
    publish(live_quote("AAPL", price: 104.5))
    refresh
    expect_chart(price: 104.5)

    travel(1.second)
    publish(live_quote("AAPL", price: 105.0))
    refresh
    expect(page).to have_css(".asset-price", text: "$105.00").and have_css("#live_chart_point[data-price='105.0']", visible: :all)
    expect(chart).to include("price" => 104.5)

    page.execute_script("const start = performance.now.bind(performance); performance.now = () => start() + 60000")
    refresh
    expect_chart(price: 105.0, shown: 5136)
  end

  it "keeps the indicators in line with it, and the reader's zoom", :aggregate_failures do
    visit instrument_path("AAPL", sma_periods: [20], rsi_periods: [14])
    expect_chart(".rsi-pane canvas", days: %w[2026-12-21 2026-12-22], shown: 52)

    publish(live_quote("AAPL", price: 104.5))
    refresh
    expect_chart(".rsi-pane canvas", days: %w[2026-12-22 2026-12-23], shown: 53)
    expect_chart(price: 104.5)

    travel(1.day)
    page.execute_script("Chart.getChart(document.querySelector('.chart-body canvas')).zoomScale('x', { min: 10, max: 19 })")
    publish(live_quote("AAPL", price: 105.0))
    refresh
    expect_chart(days: %w[2026-12-23 2026-12-24], price: 105.0, shown: 10)
  end
end
