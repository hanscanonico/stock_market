# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The figures of the charts", :js do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:dates) { (Date.new(2026, 1, 5)..Date.new(2026, 1, 30)).to_a }

  before do
    driven_by(:selenium_chrome_headless)
    page.driver.browser.execute_cdp("Emulation.setLocaleOverride", locale: "fr-FR")
    seed_asset_values(stock, dates) { |_date, day| { close: 1338.143 + (day * 10) } }
  end

  # One browser serves every example.
  after { page.driver.browser.execute_cdp("Emulation.setLocaleOverride") }

  def figures(canvas, day = 0)
    page.evaluate_script(<<~JS)
      (() => {
        const chart = window.Chart?.getChart(document.querySelector("#{canvas}"))
        if (!chart?.data.labels.length) return null
        chart.tooltip.setActiveElements([{ datasetIndex: 0, index: #{day} }], { x: 0, y: 0 })
        chart.update()
        return { tooltip: chart.tooltip.body[0].lines[0], ticks: chart.scales.y.ticks.map((tick) => tick.label) }
      })()
    JS
  end

  it "are written as on the page, whatever the language of the browser", :aggregate_failures do
    visit instrument_path(stock.symbol)

    expect(page.evaluate_script("(1.5).toLocaleString()")).to eq("1,5")
    eventually(include("tooltip" => "Apple Inc.: $1,338.14", "ticks" => include("$1,400"))) { figures(".chart-body canvas") }
  end

  it "never give two marks of the axis the same label, however close they are", :aggregate_failures do
    fund = create(:etf, symbol: "BIL", currency: "USD")
    seed_asset_values(fund, dates) { |_date, day| { close: 91.57 + (day * 0.0005) } }
    visit instrument_path(fund.symbol)

    eventually(include("tooltip" => end_with(": $91.57"), "ticks" => include("$91.570", "$91.580"))) { figures(".chart-body canvas") }
    expect(figures(".chart-body canvas")["ticks"].tally.values).to all(eq(1))
  end

  it "write the cents of an amount in full on a narrow axis" do
    seed_asset_values(create(:stock, symbol: "NARROW", currency: "USD"), dates) { |_date, day| { close: 1.0 + (day * 0.05) } }
    visit instrument_path("NARROW")

    expect(page).to have_css(".chart-body canvas")
    eventually(include("tooltip" => end_with(": $1.00"), "ticks" => include("$1.00", "$1.20", "$2.00"))) { figures(".chart-body canvas") }
  end

  it "give four decimals to the prices under a dollar alone, wherever the price ends" do
    closes = [338.1432, 0.0377, 0.0, -0.52, -37.63, 1.0, 0.0967]
    seed_asset_values(create(:commodity, symbol: "CL=F", name: "Oil", currency: "USD"), dates.first(7)) { |_date, day| { close: closes[day] } }
    visit instrument_path("CL=F")

    expect(page).to have_css(".chart-body canvas")
    eventually(include("tooltip" => "Oil: $338.14")) { figures(".chart-body canvas") }
    expect((1..6).map { |day| figures(".chart-body canvas", day)["tooltip"].delete_prefix("Oil: ") })
      .to eq(%w[$0.0377 $0.00 -$0.5200 -$37.63 $1.00 $0.0967])
  end

  it "keep one decimal on the axis of a rate" do
    seed_asset_values(create(:interest_rate, symbol: "^TNX"), dates) { |_date, day| { close: 4.0 + (day * 0.05) } }
    visit instrument_path("^TNX")

    expect(page).to have_css(".chart-body canvas")
    eventually(include("tooltip" => end_with(": 4%"), "ticks" => include("4.0%", "4.2%"))) { figures(".chart-body canvas") }
  end

  it "are percentages in a comparison" do
    other = create(:stock, symbol: "MSFT", name: "Microsoft", currency: "USD")
    seed_asset_values(other, dates) { |_date, day| { close: 300.0 - day } }
    visit instrument_path(other.symbol, compare_with: stock.symbol)

    expect(page).to have_css(".chart-body canvas")
    eventually(include("tooltip" => "Microsoft: 0%", "ticks" => include("-5%", "10%"))) { figures(".chart-body canvas") }
  end

  it "are written the same way in the panes under the chart" do
    seed_asset_values(stock, dates.map { |date| date + 30 }) { |_date, day| { close: 1000.0 + day, high: 2500.0, low: 900.0 } }
    visit instrument_path(stock.symbol, atr_periods: [7])

    expect(page).to have_css(".atr-pane:not([hidden]) canvas")
    eventually(include("ticks" => include("1,500"))) { figures(".atr-pane canvas") }
  end
end
