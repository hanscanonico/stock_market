# frozen_string_literal: true

require "rails_helper"

RSpec.describe "What the price of a commodity is for" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    driven_by(:rack_test)
    travel_to Time.utc(2026, 12, 22, 16)
  end

  def under(price) = find(".asset-price", exact_text: price).all(:xpath, "following-sibling::p").map(&:text)

  it "is said under its price, whatever the currency, in both languages", :aggregate_failures do
    create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD", current_price: 1.25, current_price_date: Date.current)
    create(:commodity, symbol: "GC=F", name: "Gold", current_price: 3646.7, current_price_date: Date.current)
    create(:commodity, symbol: "CL=F", name: "Crude Oil (WTI)", current_price: 81.29, current_price_date: Date.current)

    visit "/instruments/GC=F"
    expect(under("$3,646.70").first).to eq("Futures price per troy ounce (31.1 g)")

    visit "/fr/instruments/CL=F"
    expect(under("$81.29").first(2)).to eq(["soit €65.03 (€1 = $1.2500)", "Prix du contrat à terme, par baril (159 litres)"])
  end

  it "stays with the next prices" do
    create(:commodity, symbol: "GC=F", name: "Gold", current_price: 3646.7, current_price_date: 1.day.ago.to_date)
    publish(live_quote("GC=F", price: 3650.0, previous_close: 3646.7))

    visit "/instruments/GC=F/live-quote"
    expect(page.html).to include("$3,650.00", "Futures price per troy ounce (31.1 g)")
  end

  it "isn't said of a share or a coin, nor without a price", :aggregate_failures do
    create(:stock, symbol: "AAPL", name: "Apple Inc.", current_price: 214.0, current_price_date: Date.current)
    create(:crypto, symbol: "BTC-USD", name: "Bitcoin", current_price: 49_253.4, current_price_date: Date.current)
    create(:commodity, symbol: "SI=F", name: "Silver", current_price: nil)

    %w[AAPL BTC-USD SI=F].each do |symbol|
      visit "/instruments/#{symbol}"
      expect(page).to have_css("h1").and(have_no_text("Futures price")), symbol
    end
  end
end
