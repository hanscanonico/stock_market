# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotesCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:last_trades) { { "BTC-USD" => nil, "SPY" => nil } }

  before do
    travel_to(Time.utc(2026, 12, 23, 18))
    skip_sentry_job_wrapper(described_class, RefreshLiveQuotesJob)
    allow(Sentry).to receive_messages(initialized?: true, capture_message: nil)
    allow(PriceSources::YahooQuotesService).to receive(:call) { |symbols:, **| symbols.map { |symbol| quote(symbol) } }
  end

  # The hours of the day it is, and a trade a minute ago unless +last_trades+ has an older one.
  def quote(symbol)
    day = Time.current.beginning_of_day
    hours = symbol == "SPY" ? [day + 14.5.hours, day + 21.hours, "America/New_York"] : [day, day + 1.day, "UTC"]
    opens_at, closes_at, zone = hours
    live_quote(symbol, at: last_trades[symbol] || 1.minute.ago, zone: zone, opens_at: opens_at, closes_at: closes_at)
  end

  def refuse_everything
    allow(PriceSources::YahooQuotesService).to receive(:call).and_raise(PriceSources::LiveRequest::RateLimitedError)
  end

  def check(times: 1)
    times.times do |run|
      travel(15.minutes) if run.positive?
      described_class.perform_now
    end
  end

  def expect_alert(symbols, since:)
    expect(Sentry).to have_received(:capture_message)
      .once.with("LiveQuotesCheckJob: the source gives no current prices",
                 level: :error, extra: { symbols: symbols, since: since })
  end

  def expect_silence = expect(Sentry).not_to(have_received(:capture_message))

  it "says nothing while prices come" do
    check(times: 4)

    expect_silence
  end

  it "warns after half an hour without an answer", :aggregate_failures do
    refuse_everything
    check(times: 2)
    expect_silence

    travel(15.minutes)
    check
    expect_alert("BTC-USD, SPY", since: "2026-12-23T18:00:00Z")
  end

  it "takes no price from before a refusal for an answer" do
    check
    refuse_everything
    travel(15.minutes)
    check(times: 3)

    expect_alert("BTC-USD, SPY", since: "2026-12-23T18:15:00Z")
  end

  it "doesn't add up failures on both sides of an import" do
    refuse_everything
    check
    travel(15.minutes)
    create(:asset_sync_run, status: :running, created_at: 5.minutes.ago)
    check
    travel(15.minutes)
    AssetSyncRun.sole.update!(status: :completed)
    check

    expect_silence
  end

  it "counts again from the start after an answer" do
    last_trades["SPY"] = 1.hour.ago
    check(times: 2)
    travel(15.minutes)
    last_trades["SPY"] = nil
    check
    last_trades["SPY"] = 1.hour.ago
    travel(15.minutes)
    check(times: 2)

    expect_silence
  end

  it "warns of a price that stopped during the session" do
    last_trades["SPY"] = 50.minutes.ago
    check(times: 3)

    expect_alert("SPY", since: "2026-12-23T18:00:00Z")
  end

  it "still sees after midnight a bitcoin price that stopped the day before" do
    last_trades["BTC-USD"] = Time.utc(2026, 12, 23, 22)
    travel_to(Time.utc(2026, 12, 24, 1))
    check(times: 3)

    expect_alert("BTC-USD", since: "2026-12-24T01:00:00Z")
  end

  it "expects no new price from shares once their session is over" do
    last_trades["SPY"] = Time.utc(2026, 12, 23, 21)
    travel_to(Time.utc(2026, 12, 23, 22))
    check(times: 3)

    expect_silence
  end

  it "takes prices from before the opening for a holiday" do
    last_trades["SPY"] = Time.utc(2026, 12, 22, 21)
    check(times: 3)

    expect_silence
  end

  it "draws no conclusion during imports" do
    create(:asset_sync_run, status: :running, created_at: Time.current)
    check
    travel(15.minutes)
    create(:asset_sync_run, status: :running, created_at: Time.current)
    check(times: 2)

    expect_silence
  end

  it "draws no conclusion while pages use up all the requests", :aggregate_failures do
    3.times do
      LiveQuotes::Board::REQUESTS_PER_MINUTE.times { LiveQuotes::Board.request_allowed? }
      check
      travel(15.minutes)
    end

    expect_silence
    expect(PriceSources::YahooQuotesService).not_to have_received(:call)
  end

  it "asks although the lists have used up their requests" do
    LiveQuotes::Board::LIST_REQUESTS_PER_MINUTE.times { LiveQuotes::Board.request_allowed?(list: true) }
    check

    expect(PriceSources::YahooQuotesService).to have_received(:call).twice
  end

  it "does nothing with current prices switched off", :aggregate_failures do
    Flipper.disable(:live_quotes)
    check(times: 3)

    expect_silence
    expect(PriceSources::YahooQuotesService).not_to have_received(:call)
  end
end
