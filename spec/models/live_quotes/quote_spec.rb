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

    it "comes after 50 seconds outside the session, for a page that shows the price there", :aggregate_failures do
      evening = closing + 1.hour
      quote = quote(at: closing, extended: extended_hours, fetched_at: evening)

      expect(quote).not_to be_extended_stale(evening + 50.seconds)
      expect(quote).to be_extended_stale(evening + 51.seconds)
      expect(quote.with(fetched_at: closing + 4.hours)).not_to be_extended_stale(closing + 4.hours + 51.seconds)
      expect(quote.with(fetched_at: closing - 1.hour)).not_to be_extended_stale(closing - 1.hour + 51.seconds)
      expect(quote.with(extended: nil)).not_to be_extended_stale(evening + 51.seconds)
    end

    it "comes at the opening for a price read just before" do
      expect(quote(at: opening - 17.hours, fetched_at: opening - 1.minute)).to be_stale(opening)
    end
  end

  describe "#undrawn?" do
    def drawn(at, **) = live_quote("AAPL", drawn_at: at, **)

    it "comes five minutes after the day's prices, or if there were none", :aggregate_failures do
      expect(drawn(4.minutes.ago)).not_to be_undrawn(Time.current)
      expect(drawn(6.minutes.ago)).to be_undrawn(Time.current)
      expect(drawn(nil)).to be_undrawn(Time.current)
    end

    it "never comes for a session that is over" do
      expect(drawn(3.hours.ago, opens_at: 9.hours.ago, closes_at: 3.hours.ago)).not_to be_undrawn(Time.current)
    end
  end

  describe "#local_time" do
    it "is told where the asset trades" do
      expect(quote(at: Time.utc(2026, 12, 23, 20, 15)).local_time.to_s).to eq("2026-12-23 15:15:00 -0500")
    end

    it "is never later than the close, as for an index whose last value is stamped an hour after it" do
      expect(quote(at: closing + 75.minutes).local_time).to eq(closing)
    end

    it "keeps the day of a price that comes with the hours of the session before" do
      expect(quote(at: closing + 1.day).local_time).to eq(closing + 1.day)
    end
  end

  describe "#session_date" do
    let(:today) { Date.new(2026, 12, 23) }

    it "is the day of the price", :aggregate_failures do
      expect([opening, closing - 1.minute, closing, closing + 75.minutes].map { |at| quote(at: at).session_date }).to all(eq(today))
    end

    it "is Monday for a price of a Sunday evening, the start of Monday's session" do
      sunday = live_quote("GC=F", at: Time.utc(2026, 12, 27, 23), opens_at: Time.utc(2026, 12, 27, 23), closes_at: Time.utc(2026, 12, 29, 5))

      expect(sunday.session_date).to eq(Date.new(2026, 12, 28))
    end

    it "keeps the day of a price that comes with the hours of another session", :aggregate_failures do
      expect(quote(at: closing - 1.day).session_date).to eq(today - 1)
      expect(quote(at: closing + 1.day).session_date).to eq(today + 1)
    end

    it "follows a coin over midnight", :aggregate_failures do
      midnight = Time.utc(2026, 12, 24)
      dates = [midnight - 1.second, midnight].map do |at|
        live_quote("BTC-USD", at: at, zone: "UTC", opens_at: midnight - 1.day, closes_at: midnight).session_date
      end

      expect(dates).to eq([today, today + 1])
    end
  end
end
