# frozen_string_literal: true

require "rails_helper"

RSpec.describe Watchlists::BigMovesService do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:today) { Date.new(2026, 12, 23) }
  let(:user) { create(:user, watchlist_move_percent: 5) }

  # A Wednesday at noon in New York, after Tuesday's close at 100.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    allow(PriceSources::YahooQuotesService).to receive(:call).and_return([])
  end

  def watch(symbol, by: user, type: :stock, **)
    asset = Asset.find_by(symbol: symbol) || create(type, symbol: symbol, currency: "USD")
    seed_asset_values(asset, [today - 1]) { { close: 100 } } if asset.asset_values.none?
    create(:watchlist_item, user: by, asset: asset.tap(&:refresh_price_cache!), **)
  end

  def source_gives(*quotes) = allow(PriceSources::YahooQuotesService).to receive(:call).and_return(quotes)

  it "finds the moves as big as the user asked for, whichever way", :aggregate_failures do
    up, down = %w[AAPL MSFT KO].map { |symbol| watch(symbol) }
    source_gives(live_quote("AAPL", price: 105.0), live_quote("MSFT", price: 94.0), live_quote("KO", price: 104.99))
    moves = described_class.call

    expect(moves.keys).to eq([up, down])
    expect(moves.values.map(&:change)).to eq([5.0, -6.0])
  end

  it "holds each user to their own percentage, and asks for an asset once", :aggregate_failures do
    calm, off = [3, nil].map { |percent| create(:user, watchlist_move_percent: percent) }
    item = watch("AAPL", by: calm)
    [user, off].each { |other| watch("AAPL", by: other) }
    source_gives(live_quote("AAPL", price: 104.0))

    expect(described_class.call.keys).to eq([item])
    expect(PriceSources::YahooQuotesService).to have_received(:call).once.with(symbols: ["AAPL"], day: false)
  end

  it "tells about a session once, then about the next one", :aggregate_failures do
    item = watch("AAPL", moved_on: today)
    source_gives(live_quote("AAPL", price: 90.0))
    expect(described_class.call).to be_empty

    item.update!(moved_on: today - 1)
    expect(described_class.call.keys).to eq([item])
  end

  it "says nothing the next morning of a move that the nightly import missed" do
    watch("AAPL")
    travel_to(Time.utc(2026, 12, 24, 13))
    publish(live_quote("AAPL", price: 107.5, at: Time.utc(2026, 12, 23, 21), opens_at: Time.utc(2026, 12, 24, 14, 30),
                               closes_at: Time.utc(2026, 12, 24, 18)))

    expect(described_class.call).to be_empty
  end

  it "says nothing of a daily close, nor of a rate", :aggregate_failures do
    watch("AAPL")
    watch("^TNX", type: :interest_rate)
    source_gives(live_quote("^TNX", price: 150.0))

    expect(described_class.call).to be_empty
  end

  it "waits for Monday to tell a currency's move, as the source counts Friday's in on Sunday evenings", :aggregate_failures do
    gold = watch("GC=F", type: :commodity)
    euro = watch("EURUSD=X", type: :foreign_exchange, moved_on: Date.new(2026, 12, 25))
    quoted = lambda do |time, opening|
      travel_to(time)
      hours = { price: 106.0, opens_at: opening, closes_at: Time.utc(2026, 12, 29) }
      source_gives(live_quote("GC=F", **hours), live_quote("EURUSD=X", zone: "Europe/London", **hours))
      described_class.call.keys
    end

    expect(quoted.call(Time.utc(2026, 12, 27, 23, 30), Time.utc(2026, 12, 27, 23))).to eq([gold])
    expect(quoted.call(Time.utc(2026, 12, 28, 0, 5), Time.utc(2026, 12, 28))).to eq([gold, euro])
  end

  it "asks for nothing without a user who wants these emails" do
    watch("AAPL", by: create(:user))
    described_class.call

    expect(PriceSources::YahooQuotesService).not_to have_received(:call)
  end
end
