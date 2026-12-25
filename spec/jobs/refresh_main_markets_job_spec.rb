# frozen_string_literal: true

require "rails_helper"

RSpec.describe RefreshMainMarketsJob do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:symbols) { LiveQuotes::Markets::SYMBOLS.values.flatten.uniq }

  before do
    travel_to(Time.utc(2026, 12, 23, 18))
    symbols.each { |symbol| create(:index, symbol: symbol, current_price: 100, current_price_date: Date.new(2026, 12, 22)) }
  end

  it "asks for the markets of the front page in both languages, with their day, in one request", :aggregate_failures do
    expect { described_class.perform_now }.to have_enqueued_job(RefreshLiveQuotesJob).once.with(match_array(symbols), day: true)
    expect(symbols.size).to be <= PriceSources::YahooQuotesService::MAX_SYMBOLS
  end

  it "leaves out the day while its lines are recent" do
    publish(*symbols.map { |symbol| live_quote(symbol) })
    travel 1.minute

    expect { described_class.perform_now }.to have_enqueued_job(RefreshLiveQuotesJob).once.with(match_array(symbols), day: false)
  end

  it "asks for nothing once the source has refused" do
    LiveQuotes::Board.pause(15.minutes)

    expect { described_class.perform_now }.not_to have_enqueued_job
  end

  it "leaves alone those that a page has just had" do
    publish(*(symbols - ["BTC-USD"]).map { |symbol| live_quote(symbol) })

    expect { described_class.perform_now }.to have_enqueued_job(RefreshLiveQuotesJob).once.with(["BTC-USD"], day: true)
  end

  it "asks for nothing without live prices" do
    Flipper.disable(:live_quotes)

    expect { described_class.perform_now }.not_to have_enqueued_job
  end
end
