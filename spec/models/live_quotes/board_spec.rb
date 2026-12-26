# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::Board do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  def asked = enqueued_jobs.map { |job| job["arguments"].first }

  it "gives back the quotes it was given, by symbol" do
    quote = live_quote("AAPL")
    publish(quote)

    expect(described_class.read(%w[AAPL MSFT])).to eq("AAPL" => quote)
  end

  it "never goes back to an older price", :aggregate_failures do
    closing = live_quote("AAPL", price: 102.0, at: 1.minute.ago)
    publish(closing)

    travel(15.seconds) do
      publish(live_quote("AAPL", price: 101.0, at: 5.minutes.ago))

      expect(described_class.read(%w[AAPL])["AAPL"]).to have_attributes(price: 102.0, at: closing.at, fetched_at: Time.current)
      expect { described_class.ask_for(%w[AAPL]) }.to have_enqueued_job(RefreshLiveQuotesJob)
    end
  end

  it "keeps the day's prices after a newer quote for a list", :aggregate_failures do
    points = [[5.minutes.ago.to_i, 101.0]]
    drawn_at = 1.minute.ago
    publish(live_quote("AAPL", at: 1.minute.ago, points: points, drawn_at: drawn_at))
    publish(live_quote("AAPL", price: 103.0, points: nil, drawn_at: nil))
    expect(described_class.read(%w[AAPL])["AAPL"]).to have_attributes(price: 103.0, points: points, drawn_at: drawn_at)

    publish(live_quote("AAPL", points: [*points, [1.minute.ago.to_i, 102.0]]))
    publish(live_quote("AAPL", points: points))
    expect(described_class.read(%w[AAPL])["AAPL"].points.size).to eq(2)
  end

  describe "a trade outside the session" do
    let(:after_hours) { extended_hours(:after, price: 111.0, at: 1.minute.ago.round) }

    before { publish(live_quote("AAPL", extended: after_hours)) }

    def kept = described_class.read(%w[AAPL])["AAPL"].extended

    it "stays after a quote for a list, and after an older answer", :aggregate_failures do
      publish(live_quote("AAPL"))
      expect(kept).to eq(after_hours)

      publish(live_quote("AAPL", extended: extended_hours(:after, price: 112.0, at: 5.minutes.ago)))
      expect(kept).to eq(after_hours)
    end

    it "keeps its time after a list's answer with the same price, dated by its request", :aggregate_failures do
      publish(live_quote("AAPL", extended: extended_hours(:after, price: 111.0004, at: Time.current)))
      expect(kept.at).to eq(after_hours.at)

      newer = extended_hours(:after, price: 111.01, at: 1.second.from_now)
      publish(live_quote("AAPL", extended: newer))
      expect(kept).to eq(newer)
    end

    it "keeps the price at the close that futures are compared with" do
      tomorrow = extended_hours.closes_at + 1.day
      publish(live_quote("^GSPC", extended: extended_hours(:futures, price: 7450.0, base: 7440.0, at: 2.minutes.ago, closes_at: tomorrow)))
      publish(live_quote("^GSPC", extended: extended_hours(:futures, price: 7520.0, base: 7500.0, at: 1.minute.ago)))

      expect(described_class.read(%w[^GSPC])["^GSPC"].extended).to have_attributes(price: 7520.0, base: 7500.0)
    end

    it "stays until the first one of the next day, whose hours are already known" do
      hours = { opens_at: after_hours.opens_at + 1.day, closes_at: after_hours.closes_at + 1.day }
      publish(live_quote("AAPL", extended: extended_hours.with(**hours)))
      publish(live_quote("AAPL", extended: after_hours))

      expect(kept).to eq(after_hours.with(**hours))
    end
  end

  describe ".expected?" do
    before { freeze_time }

    it "is true for a symbol nobody asked for yet, or just now", :aggregate_failures do
      expect(described_class).to be_expected("AAPL")
      described_class.ask_for(%w[AAPL])
      expect(described_class).to be_expected("AAPL")
    end

    it "is false if the source doesn't know the symbol, during a pause and with the switch off", :aggregate_failures do
      publish(asked: %w[AAPL])
      expect(described_class).not_to be_expected("AAPL")

      Flipper.disable(:live_quotes)
      expect(described_class).not_to be_expected("MSFT")

      Flipper.enable(:live_quotes)
      described_class.pause(1.minute)
      expect(described_class).not_to be_expected("MSFT")
    end
  end

  it "forgets a quote after half an hour" do
    publish(live_quote("AAPL"))

    travel(31.minutes) { expect(described_class.read(%w[AAPL])).to be_empty }
  end

  it "deletes nothing while reading quotes and requests that are over", :aggregate_failures do
    allow(Rails.cache).to receive(:delete_entry).and_call_original
    described_class.ask_for(%w[AAPL MSFT])
    publish(live_quote("AAPL"), live_quote("MSFT"), asked: [])

    travel(31.minutes) do
      expect(described_class.read(%w[AAPL MSFT])).to be_empty
      expect { described_class.ask_for(%w[AAPL MSFT]) }.to have_enqueued_job(RefreshLiveQuotesJob).with(%w[AAPL MSFT], day: false)
    end
    expect(Rails.cache).not_to have_received(:delete_entry)
  end

  describe "a closing price" do
    let(:closed_at) { Time.utc(2026, 12, 23, 21) }

    def closed(symbol, **) = live_quote(symbol, at: closed_at, opens_at: closed_at - 6.5.hours, closes_at: closed_at, **)
    def kept = described_class.read(%w[AAPL MC.PA MSFT]).keys

    it "is kept until 15 hours after the close, whenever it was fetched", :aggregate_failures do
      travel_to(closed_at + 1.hour)
      publish(closed("AAPL"))

      travel_to(closed_at + 14.9.hours)
      expect(kept).to eq(%w[AAPL])
      travel_to(closed_at + 15.1.hours)
      expect(kept).to be_empty
    end

    it "goes by each exchange's own close", :aggregate_failures do
      travel_to(closed_at + 1.hour)
      publish(closed("AAPL"), closed("MC.PA", closes_at: closed_at - 4.5.hours), closed("MSFT", closes_at: closed_at + 1.hour))

      travel_to(closed_at + 1.6.hours)
      expect(kept).to eq(%w[AAPL MC.PA])
      travel_to(closed_at + 11.hours)
      expect(kept).to eq(%w[AAPL])
    end

    it "isn't kept as such while a delayed exchange can still send a later one" do
      travel_to(closed_at + 20.minutes)
      publish(closed("AAPL"))
      travel_to(closed_at + 1.hour)

      expect(kept).to be_empty
    end

    it "is kept as long if it comes again before the opening, with the hours of the next session", :aggregate_failures do
      travel_to(closed_at + 1.hour)
      publish(closed("AAPL"))
      travel_to(closed_at + 12.5.hours)
      2.times { publish(closed("AAPL", opens_at: closed_at + 17.5.hours, closes_at: closed_at + 24.hours)) }

      travel_to(closed_at + 14.9.hours)
      expect(kept).to eq(%w[AAPL])
      travel_to(closed_at + 15.1.hours)
      expect(kept).to be_empty
    end

    it "is kept half an hour if it is asked for once the 15 hours are over" do
      travel_to(closed_at + 16.hours)
      publish(closed("AAPL"))
      travel(29.minutes)

      expect(kept).to eq(%w[AAPL])
    end
  end

  describe ".ask_for" do
    it "asks once for a symbol that several people look at" do
      described_class.ask_for(%w[AAPL MSFT])
      described_class.ask_for(%w[AAPL TSLA])

      expect(asked).to eq([%w[AAPL MSFT], %w[TSLA]])
    end

    it "asks again once the quote has come", :aggregate_failures do
      described_class.ask_for(%w[AAPL])
      publish(live_quote("AAPL"))
      described_class.ask_for(%w[AAPL])

      expect(asked).to eq([%w[AAPL], %w[AAPL]])
    end

    it "expects no more of the symbols a list's answer left out", :aggregate_failures do
      described_class.ask_for(%w[AAPL MSFT GONE])
      publish(live_quote("AAPL"), live_quote("MSFT"), asked: %w[AAPL MSFT GONE])

      expect([%w[GONE], %w[MSFT GONE], []].map { |symbols| described_class.expected?(*symbols) }).to eq([false, true, false])
      described_class.ask_for(%w[AAPL MSFT GONE])
      expect(asked.last).to eq(%w[AAPL MSFT])
    end

    it "says which quotes a job is still to bring", :aggregate_failures do
      described_class.ask_for(%w[AAPL MSFT])
      publish(live_quote("AAPL"))
      expect([%w[AAPL], %w[AAPL MSFT], []].map { |symbols| described_class.on_its_way?(symbols) }).to eq([false, true, false])

      described_class.give_up(%w[AAPL MSFT])
      expect(described_class).not_to be_on_its_way(%w[MSFT])
      described_class.ask_for(%w[MSFT])
      expect(asked).to eq([%w[AAPL MSFT]])
    end

    it "asks again after ten seconds without an answer" do
      described_class.ask_for(%w[AAPL])
      travel(11.seconds) { described_class.ask_for(%w[AAPL]) }

      expect(asked.size).to eq(2)
    end

    it "leaves a symbol without an answer alone for five minutes only, as it may come back", :aggregate_failures do
      publish(live_quote("AAPL"))
      publish(asked: %w[AAPL])
      travel(4.minutes) { described_class.ask_for(%w[AAPL]) }
      expect(asked).to be_empty

      travel(6.minutes) { described_class.ask_for(%w[AAPL]) }
      expect(asked).to eq([%w[AAPL]])
    end

    it "asks for nothing during a pause", :aggregate_failures do
      described_class.pause(1.minute)
      described_class.ask_for(%w[AAPL])
      expect(asked).to be_empty

      travel(61.seconds) { described_class.ask_for(%w[AAPL]) }
      expect(asked).to eq([%w[AAPL]])
    end
  end

  it "takes no more trips to the cache for a long list than for two symbols", :aggregate_failures do
    trips = [%w[A B], ("A".."Z").to_a].map do |symbols|
      count = 0
      ActiveSupport::Notifications.subscribed(->(*) { count += 1 }, /\Acache_/) do
        described_class.ask_for(symbols)
        described_class.expected?(*symbols)
        publish(*symbols.drop(1).map { |symbol| live_quote(symbol) }, asked: symbols)
      end
      count
    end

    expect(trips.uniq).to eq([trips.first])
    expect(described_class.read(%w[B Z]).keys).to eq(%w[B Z])
  end

  describe ".paused?" do
    def import(status, started)
      create(:asset_sync_run, status: status, created_at: started)
    end

    it "is true during an import" do
      import("running", 5.minutes.ago)

      expect(described_class).to be_paused
    end

    it "is false after an import, and with one that never ended" do
      import("completed", 5.minutes.ago)
      import("running", 21.minutes.ago)

      expect(described_class).not_to be_paused
    end
  end

  it "allows thirty requests a minute", :aggregate_failures do
    freeze_time do
      expect(Array.new(31) { described_class.request_allowed? }).to eq(([true] * 30) + [false])
    end
    travel(1.minute) { expect(described_class).to be_request_allowed }
  end

  it "keeps ten of them for the pages about one asset", :aggregate_failures do
    freeze_time do
      expect(Array.new(21) { described_class.request_allowed?(list: true) }).to eq(([true] * 20) + [false])
      expect(Array.new(11) { described_class.request_allowed? }).to eq(([true] * 10) + [false])
    end
  end

  it "allows none while the cache can't count them" do
    allow(Rails.cache).to receive(:increment).and_return(nil)

    expect(described_class).not_to be_request_allowed
  end
end
