# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Current prices beside alerts", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:user) { create(:user, :pro) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:alerts) do
    [30, 25].map do |threshold|
      create(:indicator_alert, user: user, asset: apple, indicator_kind: "rsi", comparator: "is_below", threshold: threshold)
    end
  end

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(apple, Array.new(30) { |i| Date.new(2026, 12, 22) - 29 + i }) { |_date, i| { close: 100 + i } }
    apple.refresh_price_cache!
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  after { clear_emulated_width }

  def row(alert) = find("#indicator_alert_#{alert.id}")
  def come_back_to_the_page = page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")

  it "follow the asset in each of its alerts, and stay after a pause", :aggregate_failures do
    visit indicator_alerts_path
    alerts.each { |alert| expect(row(alert)).to have_text("$129.00").and have_text("Close Dec 22, 2026") }

    publish(live_quote("AAPL", price: 135.45, previous_close: 129.0))
    come_back_to_the_page
    alerts.each { |alert| expect(row(alert)).to have_text("$135.45").and have_text("Live").and have_text("▲ +5.00%") }

    within(row(alerts.first)) { click_button "Pause" }
    expect(page).to have_css("#indicator_alert_#{alerts.first.id} .badge", text: "PAUSED")
    expect(row(alerts.first)).to have_text("$135.45").and have_text("On Dec 22, 2026: RSI (14) at 100")
  end

  it "fit a 320 px phone in French", :aggregate_failures do
    emulate_width(320)
    publish(live_quote("AAPL", price: 135.45, previous_close: 129.0))
    user.update!(locale: "fr")
    visit indicator_alerts_path

    expect(page).to have_css(".live-quote-status", text: "En direct", count: 2)
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
  end
end
