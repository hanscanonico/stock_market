# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotesCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:answer) { {} }

  before do
    travel_to(Time.utc(2026, 12, 23, 18))
    create(:crypto, symbol: "BTC-USD")
    create(:etf, symbol: "SPY")
    skip_sentry_job_wrapper(described_class, RefreshLiveQuotesJob)
    allow(Sentry).to receive_messages(initialized?: true, capture_message: nil)
    allow(PriceSources::YahooQuotesService).to receive(:call) { |symbols:, **| answer.values_at(*symbols).compact }
  end

  def quoted(symbol, at: 1.minute.ago, **)
    answer[symbol] = live_quote(symbol, at: at, opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 21), **)
  end

  def expect_alert(symbols)
    described_class.perform_now
    expect(Sentry).to have_received(:capture_message)
      .once.with("LiveQuotesCheckJob: no current price for #{symbols}", level: :error, extra: anything)
  end

  def expect_silence
    described_class.perform_now
    expect(Sentry).not_to have_received(:capture_message)
  end

  it "says nothing while prices come" do
    quoted("BTC-USD")
    quoted("SPY")

    expect_silence
  end

  it "warns if the source answers nothing" do
    expect_alert("BTC-USD, SPY")
  end

  it "warns of a price that stopped during the session" do
    quoted("BTC-USD")
    quoted("SPY", at: 50.minutes.ago)

    expect_alert("SPY")
  end

  it "takes a price from before the opening for a holiday" do
    quoted("BTC-USD")
    quoted("SPY", at: Time.utc(2026, 12, 22, 21))

    expect_silence
  end

  it "lets a short refusal pass, and warns once the last prices are gone", :aggregate_failures do
    quoted("BTC-USD")
    quoted("SPY")
    described_class.perform_now
    allow(PriceSources::YahooQuotesService).to receive(:call).and_raise(PriceSources::LiveRequest::RateLimitedError)

    travel(15.minutes)
    expect_silence
    travel(16.minutes)
    expect_alert("BTC-USD, SPY")
  end

  it "does nothing with current prices switched off", :aggregate_failures do
    Flipper.disable(:live_quotes)

    expect_silence
    expect(PriceSources::YahooQuotesService).not_to have_received(:call)
  end

  it "runs twice while a quote is kept" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"]
    minutes = schedule.dig("live_quotes_check", "schedule").split.first.split(",").map(&:to_i)

    expect([*minutes, minutes.first + 60].each_cons(2).map { |first, second| second - first })
      .to all(eq(LiveQuotes::Board::KEPT_FOR.in_minutes / 2))
  end
end
