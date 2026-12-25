# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlerts::Levels do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  # Two years of sessions up to December 22: a record of 500, then a year between +low+ and +high+, and a last close of 300.
  def seed(asset, scale: 1, high: 400, low: 200)
    days = NewYorkSession.trading_days(Date.new(2024, 12, 23)..Date.new(2026, 12, 22))
    marks = { 10 => 500, days.size - 100 => high, days.size - 50 => low }
    seed_asset_values(asset, days) { |_day, i| { close: marks.fetch(i, 300) * scale } }
    asset.refresh_price_cache!
  end

  def levels(asset, decimals: 2)
    live = LiveQuotes::InstrumentPrice.build(asset: asset)
    described_class.build(live, decimals: decimals).map { |level| [level.step || level.kind, level.price] }
  end

  let(:share) { create(:stock, symbol: "AAPL") }

  it "goes from the record to the year's low, around the current price", :aggregate_failures do
    seed(share)
    expect(levels(share)).to eq([[:record, 500.0], [:year_high, 400.0], [10, 330.0], [5, 315.0], [-5, 285.0], [-10, 270.0], [:year_low, 200.0]])

    publish(live_quote("AAPL", price: 310.55, previous_close: 300.0))
    expect(levels(share)).to include([10, 341.61], [5, 326.08], [-5, 295.02], [-10, 279.5])
  end

  it "leaves out the highs and lows that the price has reached", :aggregate_failures do
    seed(share, high: 320, low: 280)
    publish(live_quote("AAPL", price: 320.0, previous_close: 300.0))
    expect(levels(share).map(&:first)).to eq([:record, 10, 5, -5, -10, :year_low])

    publish(live_quote("AAPL", price: 279.0, previous_close: 300.0, at: Time.utc(2026, 12, 23, 17, 1)))
    expect(levels(share).map(&:first)).to eq([:record, :year_high, 10, 5, -5, -10])
  end

  it "names a record of the year once" do
    seed(share)
    share.asset_values.order(:date).first(200).each(&:destroy!)
    share.refresh_price_cache!

    expect(levels(share).map(&:first)).to eq([:record, 10, 5, -5, -10, :year_low])
  end

  it "takes steps of its own for a rate and a pair of currencies", :aggregate_failures do
    seed(rate = create(:interest_rate, symbol: "^TNX"), scale: 0.01)
    expect(levels(rate)).to eq([[:record, 5.0], [:year_high, 4.0], [0.5, 3.5], [0.25, 3.25], [-0.25, 2.75], [-0.5, 2.5], [:year_low, 2.0]])

    seed(pair = create(:foreign_exchange, symbol: "EURUSD=X"), scale: 0.0036)
    expect(levels(pair, decimals: 4)).to eq([[:year_high, 1.44], [2, 1.1016], [1, 1.0908], [-1, 1.0692], [-2, 1.0584], [:year_low, 0.72]])
  end

  it "calls no close of a commodity its record, as the first ones are missing" do
    seed(gold = create(:commodity, symbol: "GC=F"))
    expect(levels(gold).map(&:first)).to eq([:year_high, 10, 5, -5, -10, :year_low])
  end

  it "has none without a price, and only steps with a short history", :aggregate_failures do
    expect(levels(share)).to be_empty
    seed_asset_values(share, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { { close: 0.02 } }
    share.refresh_price_cache!

    expect(levels(share, decimals: 4)).to eq([[10, 0.022], [5, 0.021], [-5, 0.019], [-10, 0.018]])
    expect(levels(share)).to be_empty
  end

  it "leaves out a step that the last decimal can't hold", :aggregate_failures do
    { 0.0006 => [], 0.0011 => [[10, 0.0012], [-10, 0.001]], 0.00118 => [[10, 0.0013]] }.each do |price, steps|
      coin = create(:crypto)
      seed_asset_values(coin, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { { close: price } }
      coin.refresh_price_cache!
      publish(live_quote(coin.symbol, price: price, previous_close: price))

      expect(levels(coin, decimals: 4)).to eq(steps)
    end
  end
end
