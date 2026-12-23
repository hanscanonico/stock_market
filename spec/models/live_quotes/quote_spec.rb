# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::Quote do
  include_context "with live quotes"

  let(:opening) { Time.utc(2026, 12, 23, 14, 30) }
  let(:closing) { Time.utc(2026, 12, 23, 21) }

  def quote(at:, **) = live_quote("AAPL", at: at, opens_at: opening, closes_at: closing, **)

  describe "#change" do
    it "is a percentage of the previous close" do
      expect(quote(at: opening, price: 102.0, previous_close: 100.0).change).to be_within(0.0001).of(2)
    end

    it "is in points for a rate" do
      expect(quote(at: opening, price: 4.25, previous_close: 4.5).change(points: true)).to eq(-0.25)
    end
  end

  describe "#status" do
    {
      "a trade a minute ago" => [1.hour, 1.hour + 1.minute, :live],
      "a trade 15 minutes ago" => [1.hour, 1.hour + 15.minutes, :delayed],
      "yesterday's close at the opening" => [-17.hours, 1.second, :closed],
      "yesterday's close before the opening" => [-17.hours, -1.hour, :closed],
      "the closing price" => [6.5.hours, 6.5.hours + 1.second, :closed],
      "the last trade before the close, an hour later" => [6.4.hours, 7.5.hours, :closed],
      "a delayed exchange just after the close" => [6.3.hours, 6.55.hours, :delayed]
    }.each do |moment, (traded, read, status)|
      it "is #{status} for #{moment}" do
        expect(quote(at: opening + traded).status(opening + read)).to eq(status)
      end
    end
  end

  describe "#stale?" do
    it "comes after ten seconds in a session and ten minutes outside", :aggregate_failures do
      during = quote(at: opening, fetched_at: opening + 1.hour)
      after = quote(at: closing, fetched_at: closing + 1.hour)

      expect(during).not_to be_stale(opening + 1.hour + 10.seconds)
      expect(during).to be_stale(opening + 1.hour + 11.seconds)
      expect(after).not_to be_stale(closing + 1.hour + 10.minutes)
      expect(after).to be_stale(closing + 1.hour + 11.minutes)
    end

    it "comes at the opening for a price read just before" do
      expect(quote(at: opening - 17.hours, fetched_at: opening - 1.minute)).to be_stale(opening)
    end
  end

  it "tells the time where the asset trades" do
    expect(quote(at: Time.utc(2026, 12, 23, 20, 15)).local_time.to_s).to eq("2026-12-23 15:15:00 -0500")
  end
end
