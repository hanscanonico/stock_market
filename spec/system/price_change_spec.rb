# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A price that changes on an open page", :js, :motion do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 16)
    %w[AAPL MSFT].each { |symbol| create(:stock, symbol: symbol, name: symbol, current_price: 100, current_price_date: Date.new(2026, 12, 22)) }
    publish(live_quote("AAPL", price: 101.0), live_quote("MSFT", price: 201.0))
    accept_cookie_consent
  end

  # The colours and the texts of the elements whose colour fades.
  def tints
    page.evaluate_script(<<~JS)
      document.getAnimations().filter(({ effect }) => effect.target.dataset.price).map(({ effect }) =>
        [effect.target.textContent, effect.getKeyframes()[0].color])
    JS
  end

  def color_of_the_price = find(".asset-price [data-price]").style("color")

  # Long enough to be read.
  def slow_down = page.execute_script("const run = Element.prototype.animate; Element.prototype.animate = function (frames, options) { return run.call(this, frames, { ...options, duration: 60000 }) }")

  def refresh_with(after: 1.minute, **prices)
    travel after
    publish(*prices.map { |symbol, price| live_quote(symbol.to_s, price: price) })
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
  end

  it "is tinted in the colour of its move, alone", :aggregate_failures do
    user = create(:user)
    Asset.find_each { |asset| create(:watchlist_item, user: user, asset: asset) }
    login_as(user, scope: :user)
    visit "/watchlist"
    expect(page).to have_css(".asset-table-price", text: "$101.00").and have_css(".asset-table-price", text: "$201.00")
    slow_down

    refresh_with(AAPL: 102.0, MSFT: 201.0)
    expect(page).to have_css(".asset-table-price", text: "$102.00")
    expect(tints).to eq([["$102.00", "var(--positive)"]])

    refresh_with(AAPL: 102.0, MSFT: 199.5)
    expect(page).to have_css(".asset-table-price", text: "$199.50")
    expect(tints.last).to eq(["$199.50", "var(--negative)"])
  end

  it "takes its own colour back", :aggregate_failures do
    visit "/instruments/AAPL"
    ink = color_of_the_price
    slow_down

    refresh_with(AAPL: 102.0)
    expect(page).to have_css(".asset-price", text: "$102.00")
    expect(color_of_the_price).not_to eq(ink)

    page.execute_script("document.getAnimations().forEach((animation) => animation.finish())")
    expect(color_of_the_price).to eq(ink)
  end

  it "isn't tinted for a move too small to be written", :aggregate_failures do
    visit "/instruments/AAPL"
    slow_down

    refresh_with(AAPL: 101.001)
    expect(page).to have_css("[data-price='101.001']", text: "$101.00")
    expect(tints).to be_empty
  end

  it "isn't tinted as it replaces the last close", :aggregate_failures do
    create(:stock, symbol: "NVDA", name: "NVDA", current_price: 100, current_price_date: Date.new(2026, 12, 22))
    visit "/instruments/NVDA"
    slow_down
    expect(page).to have_css(".asset-price", text: "$100.00")

    refresh_with(NVDA: 102.0)
    expect(page).to have_css(".asset-price", text: "$102.00")
    expect(tints).to be_empty
  end

  it "isn't tinted at the opening, though the quote of the day before is still at hand", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 14, 29, 30)
    create(:stock, symbol: "NVDA", name: "NVDA", current_price: 100, current_price_date: Date.new(2026, 12, 22))
    publish(live_quote("NVDA", price: 100.0, at: 17.hours.ago, opens_at: 24.hours.ago, closes_at: 17.hours.ago))
    visit "/instruments/NVDA"
    slow_down
    expect(page).to have_css(".asset-price", text: "$100.00")

    refresh_with(NVDA: 102.0)
    expect(page).to have_css(".asset-price", text: "$102.00")
    expect(tints).to be_empty

    refresh_with(NVDA: 103.0)
    expect(page).to have_css(".asset-price", text: "$103.00")
    expect(tints).to eq([["$103.00", "var(--positive)"]])
  end

  it "isn't tinted as the exchange rate turns the move of its stock round", :aggregate_failures do
    create(:foreign_exchange, symbol: "EURUSD=X", name: "EUR/USD", base_currency: "EUR", quote_currency: "USD")
    Asset.where(symbol: %w[AAPL EURUSD=X]).find_each do |asset|
      seed_asset_values(asset, [Date.new(2025, 12, 23), Date.new(2025, 12, 31), Date.new(2026, 12, 22)]) { { close: asset.symbol == "AAPL" ? 100 : 1.25 } }
      asset.refresh_price_cache!
    end
    publish(live_quote("EURUSD=X", price: 1.2), live_quote("AAPL", price: 120.0, at: 1.second.from_now))
    visit "/us-stocks-in-euros"
    slow_down
    expect(page).to have_css(".asset-table-price", text: "€100.00")

    refresh_with("EURUSD=X": 1.21, AAPL: 120.1)
    expect(page).to have_css(".asset-table-price", text: "€99.26")
    expect(tints).to be_empty

    refresh_with("EURUSD=X": 1.2, AAPL: 120.6)
    expect(page).to have_css(".asset-table-price", text: "€100.50")
    expect(tints).to eq([["€100.50", "var(--positive)"]])
    page.execute_script("document.getAnimations().forEach((animation) => animation.cancel())")

    refresh_with("EURUSD=X": 1.19, AAPL: 120.0)
    expect(page).to have_css(".asset-table-price", text: "€100.84")
    expect(tints).to be_empty

    refresh_with("EURUSD=X": 1.19, AAPL: 119.0)
    expect(page).to have_css(".asset-table-price", text: "€100.00")
    expect(tints).to eq([["€100.00", "var(--negative)"]])
  end

  it "isn't tinted by a move from the time the page was out of sight", :aggregate_failures do
    visit "/instruments/AAPL"
    slow_down
    refresh_with(after: 3.minutes, AAPL: 102.0)

    expect(page).to have_css(".asset-price", text: "$102.00")
    expect(tints).to be_empty
  end

  it "isn't tinted while its reader has paused the prices", :aggregate_failures do
    visit "/instruments/AAPL"
    slow_down
    page.execute_script("localStorage.setItem('live_prices', 'paused')")
    refresh_with(AAPL: 102.0)

    expect(page).to have_css(".asset-price", text: "$102.00")
    expect(tints).to be_empty
  end

  it "isn't tinted for a reader who asked for less motion", :aggregate_failures do
    visit "/instruments/AAPL"
    slow_down
    page.execute_script("window.matchMedia = () => ({ matches: true })")
    refresh_with(AAPL: 102.0)

    expect(page).to have_css(".asset-price", text: "$102.00")
    expect(tints).to be_empty
  end

  it "isn't tinted in place of another instrument's, as rows change places", :aggregate_failures do
    LiveQuotes::MoversBoard.write(market_movers(gainers: [market_mover("NVDA", price: 10.0), market_mover("ACME", price: 20.0)]))
    visit "/movers"
    slow_down

    LiveQuotes::MoversBoard.write(market_movers(gainers: [market_mover("ACME", price: 20.0), market_mover("NVDA", price: 11.0)]))
    page.execute_script("document.dispatchEvent(new Event('visibilitychange'))")
    expect(page).to have_css("tr:last-child .asset-table-price", text: "$11.00")
    expect(tints).to be_empty
  end
end
