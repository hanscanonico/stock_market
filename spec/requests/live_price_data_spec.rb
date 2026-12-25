# frozen_string_literal: true

require "rails_helper"

# What price_change_controller.js reads to colour a price that has just changed.
RSpec.describe "The data beside a current price" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:now) { Time.utc(2026, 12, 23, 16) }
  let(:last_close) { Date.new(2026, 12, 22) }

  before { travel_to now }

  def seed(type, symbol, currency: "USD")
    asset = create(type, symbol: symbol, name: symbol, currency: currency)
    seed_asset_values(asset, [Date.new(2025, 12, 23), Date.new(2025, 12, 31), Date.new(2026, 11, 23), last_close]) { |date, _i| { close: date == last_close ? 100 : 90 } }
    asset.refresh_price_cache!
  end

  # [whose, price, fetched at] of each price within +place+.
  def prices(path, place)
    get path, headers: { "Accept" => path.start_with?("/live-indexes") ? "text/vnd.turbo-stream.html" : "text/html" }
    response.parsed_body.css("#{place} [data-price]").map { it.to_h.values_at("data-price-of", "data-price", "data-price-at") }.uniq
  end

  it "is on the prices of the indexes, wherever they stand", :aggregate_failures do
    seed(:index, "^GSPC")
    publish(live_quote("^GSPC", price: 101.5))

    { "/" => "#live_markets", "/live-header" => ".navbar-index-link", "/live-indexes?symbols=%5EGSPC" => ".asset-table-price",
      "/instruments/%5EGSPC" => ".asset-price", "/markets-today" => ".asset-table-price" }.each do |path, place|
      expect(prices(path, place)).to eq([["^GSPC", "101.5", now.to_i.to_s]]), "missing on #{path}"
    end
  end

  it "is on the prices of the rankings, but not on a last close", :aggregate_failures do
    %w[NVDA NKE].each { |symbol| seed(:stock, symbol) }
    seed(:stock, "OR.PA", currency: "EUR")
    publish(live_quote("NVDA", price: 101.5), live_quote("OR.PA", price: 102.5))

    expect(prices("/best-performing-stocks", "#live_performers")).to eq([["NVDA", "101.5", now.to_i.to_s]])
    expect(prices("/cac-40-stocks", ".group-returns")).to eq([["OR.PA", "102.5", now.to_i.to_s]])
  end

  it "is on the price outside the session, without an age on the close above it", :aggregate_failures do
    seed(:stock, "NVDA")
    publish(live_quote("NVDA", price: 100.0, opens_at: 2.hours.from_now, closes_at: 8.hours.from_now, at: 19.hours.ago,
                               extended: extended_hours(price: 103.5, at: now)))

    expect(prices("/instruments/NVDA", ".asset-price-meta")).to eq([["NVDA", "103.5", now.to_i.to_s]])
    expect(prices("/instruments/NVDA", ".asset-price")).to eq([["NVDA", "100.0", nil]])
  end

  it "is on the movers of the day" do
    LiveQuotes::MoversBoard.write(market_movers(gainers: [market_mover("ACME", price: 20.5)]))

    expect(prices("/movers", "#live_movers")).to eq([["ACME", "20.5", now.to_i.to_s]])
  end

  it "has no age on a close without a newer price" do
    seed(:stock, "NVDA")

    expect(prices("/instruments/NVDA", ".asset-price")).to eq([["NVDA", "100.0", nil]])
  end
end
