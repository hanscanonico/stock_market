# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooQuotesService do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to Time.utc(2026, 12, 23, 20, 24, 3) }

  let(:http) { instance_double(PriceSources::ImpersonatedHttpService) }
  let(:meta) do
    { "currency" => "USD", "regularMarketPrice" => 342.25, "chartPreviousClose" => 341.5, "regularMarketTime" => 1_798_057_441,
      "exchangeTimezoneName" => "America/New_York",
      "currentTradingPeriod" => { "regular" => { "start" => 1_798_036_200, "end" => 1_798_059_600 } } }
  end

  def answer(status: 200, **metas)
    result = metas.map { |symbol, given| { "symbol" => symbol, "response" => [{ "meta" => given }] } }
    respond_with({ "spark" => { "result" => result, "error" => nil } }.to_json, status: status)
  end

  def respond_with(body, status: 200)
    allow(http).to receive(:get).and_return(PriceSources::ImpersonatedHttpService::Response.new(status: status, body: body))
  end

  def quotes(*symbols) = described_class.call(symbols: symbols, http: http)

  it "reads the price, the previous close and the session", :aggregate_failures do
    answer("AAPL" => meta)
    quote = quotes("AAPL").sole

    expect(quote).to have_attributes(symbol: "AAPL", price: 342.25, previous_close: 341.5, zone: "America/New_York")
    expect(quote.at).to eq(Time.utc(2026, 12, 23, 20, 24, 1))
    expect(quote.opens_at).to eq(Time.utc(2026, 12, 23, 14, 30))
    expect(quote.closes_at).to eq(Time.utc(2026, 12, 23, 21))
  end

  it "asks for all the symbols at once, and gives up quickly" do
    answer("AAPL" => meta, "^GSPC" => meta)
    quotes("^GSPC", "AAPL")

    expect(http).to have_received(:get)
      .with(described_class::SPARK_URL, params: { symbols: "^GSPC,AAPL", range: "1d", interval: "1d" }, timeout: 5).once
  end

  it "finds nothing for symbols that are all unknown" do
    error = { code: "Not Found", description: "No data found for spark symbols" }
    respond_with({ spark: { result: nil, error: error } }.to_json, status: 404)

    expect(quotes("HOLX")).to eq([])
  end

  it "takes any other refusal for a failure", :aggregate_failures do
    respond_with({ spark: { result: nil, error: { code: "Bad Request" } } }.to_json, status: 404)
    expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /unreadable/)

    answer(status: 500)
    expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /500/)
  end

  describe "the day's prices" do
    let(:day) do
      { "meta" => meta.merge("regularMarketDayLow" => 340.4, "regularMarketDayHigh" => 343.1), "timestamp" => [1_798_036_200, 1_798_036_500, 1_798_036_800],
        "indicators" => { "quote" => [{ "close" => [342.0, nil, 343.0] }] } }
    end

    before { respond_with({ "spark" => { "result" => [{ "symbol" => "AAPL", "response" => [day] }] } }.to_json) }

    it "come every five minutes, without the empty ones", :aggregate_failures do
      quote = described_class.call(symbols: ["AAPL"], day: true, http: http).sole

      expect(quote).to have_attributes(points: [[1_798_036_200, 342.0], [1_798_036_800, 343.0]], drawn_at: quote.fetched_at)
      expect(http).to have_received(:get).with(anything, hash_including(params: hash_including(interval: "5m")))
    end

    it "are in pounds for a share quoted in pence" do
      day["meta"] = day["meta"].merge("currency" => "GBp")
      respond_with({ "spark" => { "result" => [{ "symbol" => "SHEL.L", "response" => [day] }] } }.to_json)

      expect(described_class.call(symbols: ["SHEL.L"], day: true, http: http).sole.points.map(&:last)).to eq([3.42, 3.43])
    end

    it "stay out of a list's quotes" do
      expect(quotes("AAPL").sole).to have_attributes(points: nil, drawn_at: nil, low: 340.4, high: 343.1)
    end
  end

  it "never dates a price in the future" do
    answer("AAPL" => meta.merge("regularMarketTime" => 10.minutes.from_now.to_i))

    expect(quotes("AAPL").sole.at).to eq(Time.current)
  end

  it "leaves no closed minute before midnight for a coin", :aggregate_failures do
    midnight = Time.utc(2026, 12, 24)
    answer("BTC-USD" => meta.merge("regularMarketTime" => (midnight - 15.seconds).to_i, "exchangeTimezoneName" => "UTC",
                                   "currentTradingPeriod" => { "regular" => { "start" => midnight.to_i - 1.day, "end" => midnight.to_i - 60 } }))
    travel_to midnight + 20.seconds
    coin = quotes("BTC-USD").sole

    expect(coin.status(Time.current)).to eq(:live)
    expect(coin.status(5.minutes.from_now)).to eq(:delayed)
  end

  it "turns pence into pounds" do
    answer("SHEL.L" => meta.merge("currency" => "GBp", "regularMarketPrice" => 2754.5, "chartPreviousClose" => 2700.0))

    expect(quotes("SHEL.L").sole).to have_attributes(price: 27.545, previous_close: 27.0)
  end

  {
    "without a price" => { "regularMarketPrice" => nil },
    "at zero" => { "regularMarketPrice" => 0 },
    "without a previous close" => { "chartPreviousClose" => nil },
    "without a time" => { "regularMarketTime" => nil },
    "without a session" => { "currentTradingPeriod" => nil },
    "in an unknown time zone" => { "exchangeTimezoneName" => "Mars/Olympus" }
  }.each do |lack, attributes|
    it "leaves out a symbol #{lack}" do
      answer("AAPL" => meta.merge(attributes), "MSFT" => meta)

      expect(quotes("AAPL", "MSFT").map(&:symbol)).to eq(%w[MSFT])
    end
  end

  it "leaves out a symbol it didn't ask for, and one without an answer" do
    answer("AAPL" => meta, "MSFT" => nil, "OTHER" => meta)

    expect(quotes("AAPL", "MSFT").map(&:symbol)).to eq(%w[AAPL])
  end

  it "tells a refusal from a failure", :aggregate_failures do
    answer(status: 429)
    expect { quotes("AAPL") }.to raise_error(described_class::RateLimitedError)

    answer(status: 502)
    expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /502/)
  end

  ["<html>", "[]", "{}", '{"spark":null}'].each do |body|
    it "calls #{body} unreadable" do
      respond_with(body)

      expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /unreadable/)
    end
  end

  it "refuses more symbols than one request takes" do
    expect { quotes(*("A".."U")) }.to raise_error(ArgumentError, /21 symbols/)
  end
end
