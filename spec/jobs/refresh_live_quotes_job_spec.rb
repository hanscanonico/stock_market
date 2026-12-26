# frozen_string_literal: true

require "rails_helper"

RSpec.describe RefreshLiveQuotesJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:source) { PriceSources::YahooQuotesService }

  before { allow(source).to receive(:call) { |symbols:, **| symbols.map { |symbol| live_quote(symbol) } } }

  def shown(*symbols) = LiveQuotes::Board.read(symbols).keys

  it "stores the quotes" do
    described_class.perform_now(%w[AAPL MSFT])

    expect(shown("AAPL", "MSFT")).to eq(%w[AAPL MSFT])
  end

  it "stores the futures of an index beside its quote" do
    travel_to Time.utc(2026, 11, 24, 23)
    futures = extended_hours(:futures, price: 7458.6, base: 7440.0, at: 1.minute.ago)
    allow(source).to receive(:call).and_return([live_quote("^GSPC", at: 3.hours.ago, opens_at: 9.hours.ago, closes_at: 3.hours.ago)])
    allow(PriceSources::YahooIndexFuturesService).to receive(:call).and_return({ "^GSPC" => futures })
    described_class.perform_now(%w[^GSPC])

    expect(LiveQuotes::Board.read(%w[^GSPC])["^GSPC"].extended).to eq(futures)
  end

  it "asks for the day's prices for a page that draws them" do
    described_class.perform_now(%w[AAPL], day: true)

    expect(source).to have_received(:call).with(symbols: %w[AAPL], day: true)
  end

  it "asks for twenty symbols at a time" do
    described_class.perform_now(("A".."Z").to_a)

    expect(source).to have_received(:call).twice
  end

  it "skips a request that waited so long that nobody needs it" do
    described_class.perform_later(%w[AAPL])
    travel(31.seconds) { perform_enqueued_jobs }

    expect(source).not_to have_received(:call)
  end

  it "skips the request during an import" do
    create(:asset_sync_run, status: "running")
    described_class.perform_now(%w[AAPL])

    expect(source).not_to have_received(:call)
  end

  it "leaves an unknown symbol alone, and goes on with the others", :aggregate_failures do
    allow(source).to receive(:call).with(symbols: %w[HOLX], day: false).and_return([])
    described_class.perform_now(%w[HOLX])
    LiveQuotes::Board.ask_for(%w[HOLX AAPL])

    expect(described_class).to have_been_enqueued.with(%w[AAPL], day: false).once
  end

  it "stops earlier for a list than for one symbol", :aggregate_failures do
    freeze_time do
      LiveQuotes::Board::LIST_REQUESTS_PER_MINUTE.times { LiveQuotes::Board.request_allowed?(list: true) }
      described_class.perform_now(%w[AAPL MSFT])
      expect(source).not_to have_received(:call)

      described_class.perform_now(%w[AAPL])
      expect(source).to have_received(:call).once
    end
  end

  it "stops at the limit of requests" do
    freeze_time do
      LiveQuotes::Board::REQUESTS_PER_MINUTE.times { LiveQuotes::Board.request_allowed? }
      described_class.perform_now(%w[AAPL])
    end

    expect(source).not_to have_received(:call)
  end

  it "tells those who wait that no quote is coming", :aggregate_failures do
    allow(source).to receive(:call).with(symbols: %w[AAPL], day: false).and_raise(PriceSources::FetchError, "no")
    [%w[AAPL], %w[MSFT TSLA]].each do |symbols|
      LiveQuotes::Board.ask_for(symbols)
      expect(LiveQuotes::Board).to be_on_its_way(symbols)
      freeze_time do
        LiveQuotes::Board::LIST_REQUESTS_PER_MINUTE.times { LiveQuotes::Board.request_allowed?(list: true) }
        described_class.perform_now(symbols)
      end
      expect(LiveQuotes::Board).not_to be_on_its_way(symbols)
      Rails.cache.delete("live_quotes/paused")
    end
  end

  {
    "a minute after a failure" => [PriceSources::FetchError, 1.minute],
    "a quarter of an hour once refused" => [PriceSources::YahooQuotesService::RateLimitedError, 15.minutes]
  }.each do |pause, (error, duration)|
    it "stops for #{pause}", :aggregate_failures do
      allow(source).to receive(:call).and_raise(error, "no")
      described_class.perform_now(%w[AAPL])

      travel(duration - 1.second) { expect(LiveQuotes::Board).to be_paused }
      travel(duration + 1.second) { expect(LiveQuotes::Board).not_to be_paused }
    end
  end
end
