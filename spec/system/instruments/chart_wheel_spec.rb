# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The wheel turned over a price chart", :js do
  before do
    seed_asset_values(create(:stock, symbol: "AAPL"), (1..60).map { |n| n.days.ago.to_date }) { |_date, i| { close: 100.0 + i } }
    visit instrument_path("AAPL")
    price_chart_id
    page.scroll_to(chart, align: :center)
  end

  def chart = find(".chart-body canvas")
  def days_in_view = page.evaluate_script("((x) => x.max - x.min + 1)(#{PriceChartDatasets::CHART_JS}.scales.x)")
  def position = page.evaluate_script("Math.round(scrollY)")
  def pointer = page.driver.browser.action
  def on_chart = Selenium::WebDriver::WheelActions::ScrollOrigin.element(chart.native)

  it "scrolls the page and leaves the chart alone", :aggregate_failures do
    start = position
    pointer.scroll_from(on_chart, 0, 100).perform

    eventually(eq(start + 100)) { position }
    expect(days_in_view).to eq(60)
  end

  it "zooms with Ctrl held down, which is also how a pinch on a trackpad comes", :aggregate_failures do
    start = position
    pointer.key_down(:control).scroll_from(on_chart, 0, -300).key_up(:control).perform

    eventually(be < 60) { days_in_view }
    expect(position).to eq(start)
  end
end
