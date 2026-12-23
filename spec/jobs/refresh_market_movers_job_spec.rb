# frozen_string_literal: true

require "rails_helper"

RSpec.describe RefreshMarketMoversJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:source) { PriceSources::YahooMarketMoversService }

  before { allow(source).to receive(:call).and_return(market_movers(gainers: [market_mover("SA")])) }

  it "stores the movers" do
    described_class.perform_now

    expect(LiveQuotes::MoversBoard.read.symbols).to eq(%w[SA])
  end

  it "skips a request that waited so long that nobody needs it" do
    described_class.perform_later
    travel(31.seconds) { perform_enqueued_jobs }

    expect(source).not_to have_received(:call)
  end

  it "skips the request during an import" do
    create(:asset_sync_run, status: "running")
    described_class.perform_now

    expect(source).not_to have_received(:call)
  end

  it "counts as three of the lists' requests" do
    freeze_time { 7.times { described_class.perform_now } }

    expect(source).to have_received(:call).exactly(6).times
  end

  it "pauses the prices for longer once refused", :aggregate_failures do
    allow(source).to receive(:call).and_raise(PriceSources::LiveRequest::RateLimitedError)
    described_class.perform_now

    travel(14.minutes) { expect(LiveQuotes::Board).to be_paused }
    travel(16.minutes) { expect(LiveQuotes::Board).not_to be_paused }
  end
end
