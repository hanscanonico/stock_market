# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Markets today", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    %w[^GSPC ^N225 ^GSPTSE].each { |symbol| create(:index, symbol: symbol, currency: "USD", current_price: 60_196.63, daily_change_percent: -10.42, current_price_date: 2.days.ago.to_date) }
    create(:etf, symbol: "XLC", currency: "USD", current_price: 116.62, daily_change_percent: 1.21, current_price_date: 2.days.ago.to_date)
    create(:crypto, symbol: "BTC-USD", currency: "USD", current_price: 104_321.25, daily_change_percent: 1.5, current_price_date: 2.days.ago.to_date)
  end

  after { clear_emulated_width }

  it "opens from the home page and follows the prices", :aggregate_failures do
    visit root_path
    click_link "All markets"
    expect(page).to have_css("h1", text: "Markets today")
    expect(page).to have_css("#us_indexes", text: "60,196.63")

    publish(live_quote("^GSPC", price: 7_364.28, previous_close: 7_318.07))
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_css("#us_indexes tr", text: "7,364.28\nLive").and have_css("#us_indexes .positive", text: "+0.63%")
    expect(page).to have_css("#crypto thead", text: "Close Dec 21").and have_css("#crypto tbody tr", text: "$104,321.25")
  end

  it "announces the next session in New York as soon as one is over", :aggregate_failures do
    visit "/markets-today"
    expect(page).to have_css("#exchange_hours", exact_text: "", visible: :all)

    travel_to(Time.utc(2026, 12, 23, 21, 1))
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_css("#exchange_hours", text: "The next regular session in New York opens on Thursday, December 24 at 9:30 AM. It ends early, at 1:00 PM.")
  end

  it "puts the sectors in the day's order as the prices come, without losing the reader's place", :aggregate_failures do
    create(:etf, symbol: "XLE", currency: "USD", current_price: 95, daily_change_percent: -0.4, current_price_date: 2.days.ago.to_date)
    visit "/markets-today"
    expect(page).to have_css("#sectors tbody tr:first-child", text: "XLC")
    page.execute_script("document.querySelector('#sectors a[href$=XLE]').focus()")

    publish(live_quote("XLE", price: 103.0), live_quote("XLC", price: 98.0))
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_css("#sectors tbody tr:first-child", text: /XLE.*\+3\.00%/m).and have_css("#sectors tbody tr:last-child", text: /XLC.*-2\.00%/m)
    expect(page.evaluate_script("document.activeElement.getAttribute('href')")).to eq("/instruments/XLE")
  end

  [["/", ".market-strip", 360], ["/", ".market-strip", 800], ["/", ".market-strip", 1280], ["/markets-today", "#us_indexes", 320], ["/markets-today", "#us_indexes", 1280]].each do |path, box, width|
    it "draws the day of a market at #{path} and #{width} px without moving the page", :aggregate_failures do
      emulate_width(width)
      visit path
      expect(page).to have_css("#{box} .day-line", minimum: 1, visible: :all).and have_no_css(".day-chart-line", visible: :all)
      height = page.evaluate_script("document.querySelector('#{box}').offsetHeight")

      points = Array.new(10) { |i| [(55 - (i * 5)).minutes.ago.to_i, 60_100.0 + i] }
      publish(live_quote("^GSPC", price: 60_196.63, previous_close: 60_000.0, points: points), live_quote("BTC-USD", price: 104_000.0, previous_close: 104_321.25))
      page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
      expect(page).to have_css("#{box} .day-chart-line.is-positive", count: 1)
      expect(page.evaluate_script("[...document.querySelectorAll('#{box} .day-line')].map((line) => line.getBoundingClientRect().width)")).to all(be_between(28, 160))
      expect(page.evaluate_script("document.querySelector('#{box}').offsetHeight")).to eq(height)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(width)
    end
  end

  %w[/markets-today /fr/markets-today].each do |path|
    it "fits a 320 px phone at #{path}", :aggregate_failures do
      emulate_width(320)
      visit path

      expect(page).to have_css(".market-groups tbody tr", count: 5)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to eq(320)
      expect(page.evaluate_script("[...document.querySelectorAll('.market-groups .assets-table-container')].every(box => box.scrollWidth <= box.clientWidth)")).to be(true)
    end
  end
end
