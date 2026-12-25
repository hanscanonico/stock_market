# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::KeyFigures do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:yesterday) { Date.new(2026, 12, 22) }

  before { travel_to Time.utc(2026, 12, 23, 17) }

  # Fifty sessions up to +last_close+, each closing a dollar above the one before.
  def figures(asset, sessions: 50, last_close: yesterday, quoted: true, **)
    seed_asset_values(asset, Array.new(sessions) { |i| last_close - i }) do |_date, i|
      { open: 99.5 - i, low: 99.0 - i, high: 101.0 - i, close: 100.0 - i, volume: i.even? ? 1_000 : 3_000 }
    end
    asset.refresh_price_cache!
    quote = live_quote(asset.symbol, price: 102.0, volume: 500, low: 100.5, high: 103.0, **) if quoted
    LiveQuotes::InstrumentPrice.new(asset: asset, quote: quote).key_figures
  end

  it "are those of the quote as long as its session isn't stored", :aggregate_failures do
    shown = figures(create(:stock), previous_close: 100.2)

    expect(shown).to have_attributes(date: Date.new(2026, 12, 23), price: 102.0, previous_close: 100.2, day_range: [100.5, 103.0], volume: 500)
    expect(shown.open).to be_nil
  end

  it "are those of the last session stored without a quote, or once it is the quote's own", :aggregate_failures do
    stored = { previous_close: 99, open: 99.5, day_range: [99, 101], volume: 1_000, price: 100 }

    expect(figures(create(:stock), quoted: false)).to have_attributes(date: yesterday, **stored)
    expect(figures(create(:stock), last_close: Date.new(2026, 12, 23))).to have_attributes(date: Date.new(2026, 12, 23), **stored)
  end

  it "stop at the day of the price while a newer session is being stored" do
    apple = create(:stock)
    shown = figures(apple, quoted: false)
    Assets::Value.insert_all!([{ asset_id: apple.id, date: Date.new(2026, 12, 23), open: 150, high: 150, low: 150, close: 150, volume: 9 }])

    expect(shown).to have_attributes(date: yesterday, price: 100, previous_close: 99)
  end

  it "leave out a day's range that starts at zero, and are none at all for a newcomer", :aggregate_failures do
    expect(figures(create(:stock), low: 0.0).day_range).to be_nil
    expect(figures(create(:stock), sessions: 0, quoted: false)).not_to be_any
  end

  describe "#volume_share" do
    it "compares the volume so far with a whole day of the last fifty" do
      expect(figures(create(:stock)).volume_share).to eq(25.0)
    end

    it "stays the same once the session is stored", :aggregate_failures do
      apple = create(:stock)
      expect(figures(apple, volume: 1_000)).to have_attributes(date: Date.new(2026, 12, 23), volume_share: 50.0)

      travel_to Time.utc(2026, 12, 24, 8)
      stored = figures(apple, sessions: 1, last_close: Date.new(2026, 12, 23), quoted: false)
      expect(stored).to have_attributes(date: Date.new(2026, 12, 23), volume: 1_000, volume_share: 50.0)
    end

    it "is only given for shares and funds, as the volume", :aggregate_failures do
      expect(figures(create(:etf)).volume_share).to eq(25.0)
      expect(%i[crypto index commodity].map { figures(create(it)).volume }).to all(be_nil)
    end

    it "needs a volume and fifty sessions", :aggregate_failures do
      expect([0, nil].map { figures(create(:stock), volume: it).volume_share }).to all(be_nil)
      expect(figures(create(:stock), sessions: 49)).to have_attributes(volume: 500, volume_share: nil)
    end

    it "is left out on the day of a split, as the volumes before it count other shares" do
      expect(figures(create(:stock), previous_close: 25.0)).to have_attributes(volume: 500, volume_share: nil)
    end
  end
end
