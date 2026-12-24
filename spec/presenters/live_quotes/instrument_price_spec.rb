# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::InstrumentPrice do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  describe "#day_in_progress" do
    def day_in_progress(asset, at:, last_close:, previous_close: 100.0, zone: "America/New_York")
      travel_to(at)
      asset.update!(current_price: 100, current_price_date: last_close)
      quote = live_quote(asset.symbol, price: 104.123456, previous_close: previous_close, zone: zone)
      described_class.new(asset: asset, quote: quote).day_in_progress
    end

    let(:monday) { Time.utc(2026, 12, 14, 17) }
    let(:friday) { Date.new(2026, 12, 11) }

    it "is today's bar at the price of the moment, as a close would be stored" do
      expect(day_in_progress(create(:stock), at: monday, last_close: friday))
        .to eq(Assets::Value::Bar.new(date: Date.new(2026, 12, 14), close: BigDecimal("104.1235")))
    end

    it "waits for the close of the day before", :aggregate_failures do
      tokyo = { at: Time.utc(2026, 12, 15, 0, 30), zone: "Asia/Tokyo" }
      share = create(:stock, symbol: "7203.T")

      expect(day_in_progress(share, **tokyo, last_close: friday, previous_close: 103.0)).to be_nil
      expect(day_in_progress(share, **tokyo, last_close: Date.new(2026, 12, 14))).to be_present
    end

    it "sees that a market had a holiday since its last close", :aggregate_failures do
      after_christmas = { at: Time.utc(2026, 12, 28, 17), last_close: Date.new(2026, 12, 24), previous_close: 100.05 }

      expect(day_in_progress(create(:stock), **after_christmas)).to be_present
      expect(day_in_progress(create(:index), **after_christmas)).to be_present
      expect(day_in_progress(create(:commodity), **after_christmas)).to be_nil
    end

    it "takes a coin's weekend into account", :aggregate_failures do
      expect(day_in_progress(create(:crypto), at: monday, last_close: friday, zone: "UTC")).to be_nil
      expect(day_in_progress(create(:crypto), at: monday, last_close: Date.new(2026, 12, 13), zone: "UTC")).to be_present
    end
  end
end
