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

  it "offers the way back to the whole period, once zoomed in only", :aggregate_failures do
    expect(page).to have_no_button("Reset Zoom")
    pointer.key_down(:control).scroll_from(on_chart, 0, -300).key_up(:control).perform

    click_button "Reset Zoom"
    eventually(eq(60)) { days_in_view }
    expect(page).to have_no_button("Reset Zoom")
  end

  context "with the narrowest screen, in French" do
    before { emulate_width(320) }
    after { clear_emulated_width }

    it "keeps the way back inside the card" do
      visit instrument_path("AAPL", locale: :fr)
      page.scroll_to(chart, align: :center)
      price_chart_id
      pointer.key_down(:control).scroll_from(on_chart, 0, -300).key_up(:control).perform

      edges = [find_button("Annuler le zoom"), find(".chart-container")].map { |element| element.evaluate_script("this.getBoundingClientRect().right") }
      expect(edges.first).to be < edges.last
    end
  end

  it "keeps the keyboard beside the chart once the zoom is reset", :aggregate_failures do
    pointer.key_down(:control).scroll_from(on_chart, 0, -300).key_up(:control).perform
    find_button("Reset Zoom").send_keys(:enter)

    eventually(eq(60)) { days_in_view }
    expect(page.evaluate_script("document.activeElement.textContent")).to eq("Line")
  end
end
