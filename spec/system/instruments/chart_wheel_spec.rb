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
  def days_in_view = read_price_chart("chart.scales.x.max - chart.scales.x.min + 1")
  def position = page.evaluate_script("Math.round(scrollY)")
  def pointer = page.driver.browser.action
  def on_chart = Selenium::WebDriver::WheelActions::ScrollOrigin.element(chart.native)
  def zoom_in = pointer.key_down(:control).scroll_from(on_chart, 0, -300).key_up(:control).perform
  def zoom_line = find(".chart-zoom")
  def box(element) = element.evaluate_script("this.getBoundingClientRect().toJSON()")

  # Of two days in the same month or year, only the last says which.
  def days_drawn
    first, last = read_price_chart("[chart.scales.x.min, chart.scales.x.max].map((i) => chart.data.labels[i])").map(&:to_date)
    /\A#{first.strftime('%b %-d')}\b.* – .*\b#{last.strftime('%-d, %Y')}\n/
  end

  it "scrolls the page and leaves the chart alone", :aggregate_failures do
    start = position
    pointer.scroll_from(on_chart, 0, 100).perform

    eventually(eq(start + 100)) { position }
    expect(days_in_view).to eq(60)
  end

  it "zooms with Ctrl held down, which is also how a pinch on a trackpad comes", :aggregate_failures do
    start = position
    zoom_in

    eventually(be < 60) { days_in_view }
    expect(position).to eq(start)
  end

  it "is explained under the chart, then the days in view take that place with the way back", :aggregate_failures do
    expect(zoom_line.text).to eq("Hold Ctrl and scroll, or pinch a trackpad, to zoom in. Then drag to move.")
    zoom_in

    expect(page).to have_button("Reset zoom")
    expect(zoom_line.text).to match(days_drawn)

    click_button "Reset zoom"
    eventually(eq(60)) { days_in_view }
    expect(page).to have_no_button("Reset zoom").and have_css(".chart-zoom", text: "to zoom in")
  end

  it "is explained again on the way back to the page, whose chart is drawn whole", :aggregate_failures do
    zoom_in
    expect(page).to have_button("Reset zoom")
    wait_for_turbo { click_link "Stocks", match: :first }
    wait_for_turbo { page.go_back }

    expect(page).to have_css(".chart-zoom", text: "to zoom in").and have_no_button("Reset zoom")
    expect(days_in_view).to eq(60)
  end

  context "without the part of the chart that zooms" do
    before do
      page.driver.browser.execute_cdp("Network.enable")
      page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: ["*/chartjs-plugin-zoom*"])
      visit instrument_path("AAPL")
    end

    after { page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: []) }

    it "is not promised under it", :aggregate_failures do
      expect(days_in_view).to eq(60)
      expect(zoom_line.text).to eq("")
    end
  end

  context "with fingers on the narrowest screen, in French" do
    before do
      emulate_width(320)
      touch_screen(true)
    end

    after do
      touch_screen(false)
      clear_emulated_width
    end

    it "moves nothing on the page", :aggregate_failures do
      visit instrument_path("AAPL", locale: :fr)
      page.scroll_to(chart, align: :center)
      price_chart_id
      expect(zoom_line.text).to eq("Pincez pour zoomer, puis faites glisser.")

      places = [box(chart)["top"], box(zoom_line)["height"]]
      zoom_in
      expect(page).to have_button("Dézoomer")
      expect([box(chart)["top"], box(zoom_line)["height"]]).to eq(places)
      expect(page_overflow).to eq(0)
    end
  end

  it "keeps the keyboard under the chart once the zoom is reset", :aggregate_failures do
    zoom_in
    find_button("Reset zoom").send_keys(:enter)

    eventually(eq(60)) { days_in_view }
    expect(page).to have_css(".chart-zoom:focus")
  end
end
