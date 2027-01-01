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

  # An RSI near 45: a fall of 15 brings it below 30.
  def undecided_stock(symbol)
    close = 175.0
    create(:stock, symbol: symbol, name: "#{symbol.capitalize} Inc.", currency: "USD").tap do |stock|
      seed_asset_values(stock, Array.new(40) { |i| Date.new(2026, 12, 22) - 39 + i }) { |_date, i| { close: close += (i % 4).zero? ? 2.5 : -1.0 } }
      stock.refresh_price_cache!
    end
  end

  def price_moves_to(price) = follow(live_quote("DOWN", price: price, previous_close: 61.0))

  def follow(quote)
    publish(quote)
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
  end

  def table_overflow = find(".assets-table-container").evaluate_script("this.scrollWidth - this.clientWidth")

  it "follow the price on a ready-made screen", :aggregate_failures do
    visit "/screeners/oversold-stocks"
    expect(match).to have_text("0.00").and have_text("$61.00").and have_no_text("Now")

    price_moves_to(63.05)
    expect(match).to have_text("Now 13.62").and have_text("$63.05")
    price_moves_to(67.0)
    expect(match).to have_text("Now 31.58, no longer a match")
  end

  { 320 => "/screeners/oversold-stocks", 360 => "/fr/screeners/oversold-stocks" }.each do |width, path|
    it "leave nothing of the table off a #{width} px phone on #{path}" do
      emulate_width(width)
      visit path
      price_moves_to(67.0)

      expect(match).to have_text(/31[.,]58, (no longer a match|hors critère)/)
      expect(table_overflow).to eq(0)
    end
  end

  [320, 360, 390].each do |width|
    it "leave nothing of the table off a #{width} px phone after hours, in French", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 23))
      emulate_width(width)
      visit "/fr/screeners"
      follow(closing_quote("DOWN", price: 63.05, previous_close: 61.0, extended: extended_hours(:after, price: 64.1, at: 1.minute.ago)))

      expect(match).to have_text(/13,62\s+63,05 \$\s+Hors séance\s+\+1,67 %/)
      expect(table_overflow).to eq(0)
    end
  end

  it "follow the price on the screener's front page, without an account", :aggregate_failures do
    visit "/screeners"
    expect(match).to have_text("0.00").and have_text("$61.00").and have_no_text("Now")

    price_moves_to(67.0)
    expect(match).to have_text("Now 31.58, no longer a match").and have_text("$67.00")
  end

  it "are joined by the stocks that come to match, on a 320 px phone in French", :aggregate_failures do
    late = undecided_stock("LATE")
    emulate_width(320)
    visit "/fr/screeners/oversold-stocks"
    expect(find_by_id("new_matches")).to have_text("Pendant l'ouverture de New York, les nouvelles actions").and have_no_text("LATE")

    publish(live_quote("LATE", price: late.current_price - 15, previous_close: late.current_price))
    price_moves_to(63.05)
    expect(find_by_id("new_matches")).to have_css(".asset-table-row", text: "LATE")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
    click_link "Voir celle qui s'y ajoute depuis"
    expect(page).to have_css("#new_matches:target")
    expect(page.evaluate_script("document.querySelector('#new_matches h2').getBoundingClientRect().top")).to be > 61
  end

  it "are joined by the assets that come to match in a member's scan, on a 320 px phone in French", :aggregate_failures do
    late = undecided_stock("LATE")
    emulate_width(320)
    login_as(create(:user, locale: "fr"), scope: :user)
    visit screeners_path(locale: :fr, category: "stock", indicator_kind: "rsi", period: 14, output: "value",
                         comparator: "is_below", threshold: 30)
    expect(match).to have_text("61,00 $")
    expect(find_by_id("new_matches")).to have_text("Pendant l'ouverture de leurs marchés, les nouveaux actifs").and have_no_text("LATE")

    publish(live_quote("LATE", price: late.current_price - 15, previous_close: late.current_price))
    price_moves_to(63.05)
    expect(find_by_id("new_matches")).to have_css(".asset-table-row", text: "LATE")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
    click_link "Voir celui qui s'y ajoute depuis"
    expect(page).to have_css("#new_matches:target").and have_css(".asset-table-row", text: "DOWN")
  end

  it "follow the price in a member's scan, on a 320 px phone in French", :aggregate_failures do
    emulate_width(320)
    login_as(create(:user, locale: "fr"), scope: :user)
    visit screeners_path(locale: :fr, category: "stock", indicator_kind: "rsi", period: 14, output: "value",
                         comparator: "is_below", threshold: 30)
    expect(match).to have_text("61,00 $")

    price_moves_to(67.0)
    expect(match).to have_text("31,58, hors critère").and have_text("67,00 $")
    expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
  end
end
