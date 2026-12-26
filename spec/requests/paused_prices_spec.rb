# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Prices paused by their reader" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 20, 15)
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 22))
  end

  def ask(path)
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html", "X-Prices-Paused" => "1" }
    response.parsed_body.text.squish
  end

  def next_update = response.headers["X-Next-Update"]

  it "come once, and are no longer called live", :aggregate_failures do
    publish(live_quote("AAPL", price: 102.5))

    expect(ask("/instruments/AAPL/live-quote")).to start_with("$102.50 ▲ +$2.50 (+2.50%) today Paused · 3:15 PM in New York Resume updates")
    expect(next_update).to eq("0")
    expect(response.body).not_to include("tab-price")

    expect(ask("/live-prices?symbols=AAPL")).to include("$102.50 Paused")
    expect(next_update).to eq("0")
  end

  it "are no longer called live in the strip of markets, the guides and the movers either", :aggregate_failures do
    create(:index, symbol: "^GSPC", current_price: 100, current_price_date: Date.new(2026, 12, 22))
    publish(live_quote("^GSPC", price: 102.5), live_quote("AAPL", price: 102.5))
    LiveQuotes::MoversBoard.write(market_movers(gainers: [market_mover("AAPL")]))

    ["/live-markets", "/live-snapshot?symbols=AAPL", "/live-movers"].each do |path|
      expect(ask(path)).to include("Paused"), path
      expect(response.parsed_body.css(".live-quote-status:not(.visually-hidden)").map { |status| status["class"][/is-\w+/] }).to eq(["is-paused"]), path
    end
  end

  it "are waited for" do
    ask("/instruments/AAPL/live-quote")

    expect(next_update).to eq("1")
  end

  it "stay a market's close after its session" do
    publish(live_quote("AAPL", at: 90.minutes.ago, closes_at: 90.minutes.ago))

    expect(ask("/instruments/AAPL/live-quote")).to include("Market closed")
  end
end
