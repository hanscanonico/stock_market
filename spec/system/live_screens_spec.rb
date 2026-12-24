# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The matches of a screen at the current price", :js do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:down) { create(:stock, symbol: "DOWN", name: "Down Inc.", currency: "USD") }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(down, Array.new(40) { |i| Date.new(2026, 12, 22) - 39 + i }) { |_date, i| { close: 100 - i } }
    down.refresh_price_cache!
    accept_cookie_consent
  end

  after { clear_emulated_width }

  def match = find(".asset-table-row", text: "DOWN")

  def price_moves_to(price)
    publish(live_quote("DOWN", price: price, previous_close: 61.0))
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
  end

  it "follow the price on a ready-made screen", :aggregate_failures do
    visit "/screeners/oversold-stocks"
    expect(match).to have_text("0.00").and have_text("$61.00").and have_no_text("Now")

    price_moves_to(63.05)
    expect(match).to have_text("Now 13.62").and have_text("$63.05")
    price_moves_to(67.0)
    expect(match).to have_text("Now 31.58, no longer a match")
  end

  it "follow the price in a member's scan, on a 320 px phone in French", :aggregate_failures do
    emulate_width(320)
    login_as(create(:user, locale: "fr"), scope: :user)
    visit screeners_path(locale: :fr, category: "stock", indicator_kind: "rsi", period: 14, output: "value",
                         comparator: "is_below", threshold: 30)
    expect(match).to have_text("$61.00")

    price_moves_to(67.0)
    expect(match).to have_text("Actuel 31.58, hors critère").and have_text("$67.00")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
  end
end
