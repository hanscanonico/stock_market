# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The watchlist during the day", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before { travel_to Time.utc(2026, 12, 23, 18) }
  after { clear_emulated_width }

  let(:points) { [104_300, 104_350, 104_400].each_with_index.map { |price, i| [(60 - (i * 20)).minutes.ago.to_i, price] } }

  [["en", 1280], ["en", 700], ["fr", 700], ["en", 320], ["fr", 320]].each do |language, width|
    it "draws each asset's day once it is known, at #{width} px in #{language}", :aggregate_failures do
      user = create(:user, locale: language)
      asset = create(:stock, symbol: "BRK-B", name: "State Street SPDR S&P 500 ETF Trust", currency: "USD", current_price: 104_321.25, daily_change_percent: -10.55,
                             current_price_date: Date.new(2026, 12, 22))
      create(:watchlist_item, user: user, asset: asset)
      publish(live_quote("BRK-B", price: 104_425.5, previous_close: 104_321.25, points: nil, drawn_at: nil))
      login_as(user, scope: :user)
      emulate_width(width)
      visit "/watchlist"
      expect(page).to have_css(".asset-table-row .day-line", visible: :all).and have_no_css(".day-chart-line", visible: :all)
      height = find(".asset-table-row").native.size.height

      publish(live_quote("BRK-B", price: 104_425.5, previous_close: 104_321.25, points: points))
      expect(page).to have_css(".asset-table-row .day-chart-line.is-positive", visible: :all)
      expect(find(".asset-table-row").native.size.height).to eq(height)
      expect(page.evaluate_script("[document.documentElement, document.querySelector('.assets-table-container')].map(box => box.scrollWidth - box.clientWidth)"))
        .to eq([0, 0])
    end
  end

  it "keeps the longest changes on one line, beside the day and not over it", :aggregate_failures do
    rate = create(:interest_rate, symbol: "^TNX", name: "US 10 Year Treasury", current_price: 4.5, daily_change_percent: -0.2, current_price_date: Date.new(2026, 12, 22))
    user = create(:user)
    create(:watchlist_item, user: user, asset: rate)
    publish(live_quote("^TNX", price: 4.37, previous_close: 4.5, points: [4.45, 4.4, 4.38].each_with_index.map { |price, i| [(60 - (i * 20)).minutes.ago.to_i, price] }))
    login_as(user, scope: :user)
    emulate_width(1280)
    visit "/watchlist"

    badge, line = [".market-day > span", ".day-line"].map { |css| page.evaluate_script("document.querySelector('#{css}').getBoundingClientRect().toJSON()") }
    expect(find(".market-day > span").text).to eq("▼ -0.13 pt")
    expect(badge["height"]).to be < 30
    expect(line["right"]).to be < badge["left"]
  end

  it "sums up the day again at each price, and once the reader comes back", :aggregate_failures do
    user = create(:user)
    %w[AAPL MSFT TSLA].each do |symbol|
      asset = create(:stock, symbol: symbol, currency: "USD", current_price: 100, daily_change_percent: 1, current_price_date: Date.new(2026, 12, 22))
      create(:watchlist_item, user: user, asset: asset)
    end
    publish(*%w[AAPL MSFT TSLA].map { |symbol| live_quote(symbol, price: 101.0, points: nil, drawn_at: nil) })
    login_as(user, scope: :user)
    visit "/watchlist"
    expect(page).to have_css("#watchlist_day", text: "3 up. Largest move: AAPL +1.00%")

    publish(live_quote("AAPL", price: 101.0, points: points), live_quote("MSFT", price: 93.0, points: points), live_quote("TSLA", price: 102.0, points: points))
    expect(page).to have_css("#watchlist_day", text: "2 up, 1 down. Largest move: MSFT -7.00%")

    click_link "Scan my watchlist"
    expect(page).to have_no_css("#watchlist_day")
    page.go_back
    expect(page).to have_css("#watchlist_day", text: "2 up, 1 down. Largest move: MSFT -7.00%")
  end

  [["en", 375], ["fr", 390]].each do |language, width|
    it "gives its categories two lines at #{width} px in #{language}", :aggregate_failures do
      login_as(create(:user, locale: language), scope: :user)
      emulate_width(width)
      visit "/watchlist"

      expect(all(".category-pill").map { |pill| pill.rect.y.round }.tally.values).to eq([5, 4])
      expect(page_overflow).to eq(0)
    end
  end
end
