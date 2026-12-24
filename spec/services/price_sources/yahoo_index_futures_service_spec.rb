# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooIndexFuturesService do
  include ActiveSupport::Testing::TimeHelpers

  let(:http) { instance_double(PriceSources::ImpersonatedHttpService) }
  let(:close) { Time.utc(2026, 12, 23, 21) }
  let(:session) { hours(Time.utc(2026, 12, 24, 14, 30), Time.utc(2026, 12, 24, 18)) }

  before { travel_to Time.utc(2026, 12, 24, 13) }

  def hours(opens_at, closes_at) = { start: opens_at.to_i, end: closes_at.to_i }

  def result(symbol, points, **meta)
    meta = { currency: "USD", exchangeTimezoneName: "America/New_York", chartPreviousClose: 7300.0, **meta }
    { symbol: symbol, response: [{ meta: meta, timestamp: points.keys.map(&:to_i), indicators: { quote: [{ close: points.values }] } }] }
  end

  def index(*times, regular: session)
    result("^GSPC", times.index_with(7378.44), currentTradingPeriod: { regular: regular })
  end

  # Their points cover the 15 minutes after their time: 7440 is the price at the close.
  def futures(symbol = "ES=F", close: self.close)
    day = hours(Time.utc(2026, 12, 24, 5), Time.utc(2026, 12, 25, 4, 59))
    points = { close - 30.minutes => 7400.0, close - 15.minutes => 7440.0, close => 7500.0 }
    result(symbol, points, instrumentType: "FUTURE", regularMarketPrice: 7458.6, regularMarketTime: 10.minutes.ago.to_i,
                           currentTradingPeriod: { regular: day })
  end

  def answer(*results, status: 200)
    body = { spark: { result: results } }.to_json
    allow(http).to receive(:get).and_return(PriceSources::ImpersonatedHttpService::Response.new(status: status, body: body))
  end

  def call = described_class.call(http: http)

  it "gives each index the last price of its futures, and their price as it closed", :aggregate_failures do
    answer(index(close - 15.minutes, close), futures, futures("NQ=F"))

    expect(call.keys).to eq(%w[^GSPC ^NDX])
    expect(call["^GSPC"]).to have_attributes(price: 7458.6, base: 7440.0, at: 10.minutes.ago, session: :futures,
                                             opens_at: Time.utc(2026, 12, 24, 5), closes_at: Time.utc(2026, 12, 25, 5))
  end

  it "asks for all of them at once" do
    answer
    call

    expect(http).to have_received(:get)
      .with(anything, params: { symbols: "^GSPC,ES=F,NQ=F,YM=F,RTY=F", range: "5d", interval: "15m" }, timeout: 5).once
  end

  it "knows the close of a day whose last point is fifteen minutes older" do
    answer(index(close - 30.minutes, close - 15.minutes), futures)

    expect(call["^GSPC"].base).to eq(7440.0)
  end

  it "knows the close of a short day" do
    one_o_clock = Time.utc(2026, 11, 27, 18)
    answer(index(one_o_clock - 15.minutes, one_o_clock), futures(close: one_o_clock))

    expect(call["^GSPC"].base).to eq(7440.0)
  end

  it "waits for the last prices of a session that has just ended", :aggregate_failures do
    travel_to close + 1.minute
    today = hours(close - 6.5.hours, close)

    answer(index(close - 30.minutes, regular: today), futures)
    expect(call).to be_empty
    answer(index(close - 15.minutes, regular: today), futures)
    expect(call["^GSPC"].base).to eq(7440.0)
  end

  it "gives nothing in a session, or without a close to start from", :aggregate_failures do
    answer(index(close, regular: hours(1.hour.ago, 1.hour.from_now)), futures)
    expect(call).to be_empty
    answer(futures)
    expect(call).to be_empty
    answer(index, futures)
    expect(call).to be_empty
  end

  it "leaves out futures without a price at the close" do
    answer(index(close), result("ES=F", { close => 7500.0 }, currentTradingPeriod: { regular: session }, regularMarketPrice: 7458.6, regularMarketTime: 1))

    expect(call).to be_empty
  end

  it "refuses an answer it can't read" do
    allow(http).to receive(:get).and_return(PriceSources::ImpersonatedHttpService::Response.new(status: 200, body: "{}"))

    expect { call }.to raise_error(PriceSources::FetchError)
  end
end
