# frozen_string_literal: true

require "rails_helper"

RSpec.describe "How unusual the move of the day is" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:closes) { { Date.new(2025, 4, 4) => 95.0, Date.new(2025, 4, 7) => 100.0, Date.new(2026, 12, 21) => 100.0, Date.new(2026, 12, 22) => 100.0 } }

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  def follow(type, symbol, name, days = closes)
    dates = [Date.new(2025, 1, 2), Date.new(2025, 4, 3), *days.keys]
    create(type, symbol: symbol, name: name, currency: "USD").tap do |asset|
      seed_asset_values(asset, dates) { |date, _i| { close: days.fetch(date, 100.0) } }
      asset.refresh_price_cache!
    end
  end

  def line(path)
    get path
    response.parsed_body.css("#live_quote p").map { |text| text.text.squish }.grep(/largest one-day|en un jour/)
  end

  it "compares the move so far with the last one as large, in both languages", :aggregate_failures do
    follow(:stock, "AAPL", "Apple Inc.")
    publish(live_quote("AAPL", price: 97.0))

    expect(line("/instruments/AAPL")).to eq(["If the day ended here, it would be its largest one-day fall since Apr 4, 2025 (-5.00%)."])
    expect(line("/fr/instruments/AAPL")).to eq(["Si la journée s'arrêtait là, ce serait sa plus forte baisse en un jour depuis le 4 avril 2025 (-5,00 %)."])
  end

  it "follows the price", :aggregate_failures do
    follow(:index, "^GSPC", "S&P 500")
    publish(live_quote("^GSPC", price: 99.5))
    expect(line("/instruments/%5EGSPC")).to be_empty

    publish(live_quote("^GSPC", price: 94.0))
    get live_quote_instrument_path("^GSPC"), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(response.body).to include("it would be its largest one-day fall since our data starts, in January 2025.")
  end

  it "speaks of a finished day once the market has closed, then of the stored close", :aggregate_failures do
    asset = follow(:stock, "AAPL", "Apple Inc.")
    closing = Time.utc(2026, 12, 23, 21)
    travel_to(closing + 1.hour)
    publish(live_quote("AAPL", price: 104.0, at: closing, opens_at: closing - 6.5.hours, closes_at: closing))
    expect(line("/instruments/AAPL")).to eq(["Its largest one-day rise since Apr 7, 2025 (+5.26%)."])

    seed_asset_values(asset, [Date.new(2026, 12, 23)]) { { close: 104.0 } }
    asset.refresh_price_cache!
    expect(line("/instruments/AAPL")).to eq(["Its largest one-day rise since Apr 7, 2025 (+5.26%)."])
  end

  it "waits for the close of the day before", :aggregate_failures do
    follow(:crypto, "BTC-USD", "Bitcoin")
    [[Time.utc(2026, 12, 23, 1), 1], [Time.utc(2026, 12, 24, 1), 0]].each do |now, lines|
      travel_to(now)
      publish(live_quote("BTC-USD", price: 96.0, zone: "UTC"))
      expect(line("/instruments/BTC-USD").size).to eq(lines)
    end
  end

  it "leaves out rates, currencies and commodities, and shares that no longer trade", :aggregate_failures do
    { interest_rate: "^TNX", foreign_exchange: "EURUSD=X", commodity: "GC=F" }.each do |type, symbol|
      follow(type, symbol, symbol)
      publish(live_quote(symbol, price: 96.0))
      expect(line("/instruments/#{ERB::Util.url_encode(symbol)}")).to be_empty
    end

    follow(:stock, "GONE", "Gone Inc.", { Date.new(2026, 3, 2) => 100.0, Date.new(2026, 3, 3) => 90.0 })
    expect(line("/instruments/GONE")).to be_empty
  end
end
