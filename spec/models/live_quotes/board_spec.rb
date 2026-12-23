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
      expect(described_class).not_to be_awaited("AAPL")
    end
  end

  it "forgets a quote after half an hour" do
    publish(live_quote("AAPL"))

    travel(31.minutes) { expect(described_class.read(%w[AAPL])).to be_empty }
  end

  describe ".ask_for" do
    it "asks once for a symbol that several people look at" do
      described_class.ask_for(%w[AAPL MSFT])
      described_class.ask_for(%w[AAPL TSLA])

      expect(asked).to eq([%w[AAPL MSFT], %w[TSLA]])
    end

    it "asks again once the quote has come", :aggregate_failures do
      described_class.ask_for(%w[AAPL])
      expect(described_class).to be_awaited("AAPL")

      publish(live_quote("AAPL"))
      expect(described_class).not_to be_awaited("AAPL")

      described_class.ask_for(%w[AAPL])
      expect(asked).to eq([%w[AAPL], %w[AAPL]])
    end

    it "waits for no symbol of a list once its answer has come", :aggregate_failures do
      described_class.ask_for(%w[AAPL MSFT GONE])
      expect(described_class).to be_awaited("MSFT")

      publish(live_quote("AAPL"), live_quote("MSFT"), asked: %w[AAPL MSFT GONE])
      expect(described_class).not_to be_awaited("AAPL", "MSFT", "GONE")
    end

    it "asks again after ten seconds without an answer" do
      described_class.ask_for(%w[AAPL])
      travel(11.seconds) { described_class.ask_for(%w[AAPL]) }

      expect(asked.size).to eq(2)
    end

    it "leaves a symbol the source doesn't know alone for an hour", :aggregate_failures do
      publish(asked: %w[GONE])
      described_class.ask_for(%w[GONE])
      expect(asked).to be_empty

      travel(61.minutes) { described_class.ask_for(%w[GONE]) }
      expect(asked).to eq([%w[GONE]])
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
        described_class.awaited?(*symbols)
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
