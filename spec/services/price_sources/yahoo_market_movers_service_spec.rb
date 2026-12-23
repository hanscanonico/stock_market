# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooMarketMoversService do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to Time.utc(2026, 12, 23, 20, 24, 3) }

  let(:http) { instance_double(PriceSources::ImpersonatedHttpService) }
  let(:row) do
    { symbol: "NVDA", longName: "NVIDIA Corporation", shortName: "NVIDIA", regularMarketPrice: 140.81, marketState: "REGULAR",
      regularMarketChangePercent: 4.357819, regularMarketVolume: 196_558_036, regularMarketTime: 1_798_057_441 }
  end

  def answer(status: 200, **rankings)
    allow(http).to receive(:get) do |_url, params:, **|
      body = { finance: { result: [{ quotes: rankings.fetch(params[:scrIds].to_sym, []) }], error: nil } }.to_json
      PriceSources::ImpersonatedHttpService::Response.new(status: status, body: body)
    end
  end

  def movers = described_class.call(http: http)
  def symbols(list) = movers.lists[list].map(&:symbol)

  it "reads the three rankings of the session", :aggregate_failures do
    answer(day_gainers: [row], most_actives: [row.merge(symbol: "ANT", longName: nil, shortName: "Anthropic, PBC ")])

    expect(movers.lists.transform_values { |list| list.map(&:name) })
      .to eq(gainers: ["NVIDIA Corporation"], losers: [], most_traded: ["Anthropic, PBC"])
    expect(movers.lists[:gainers].sole)
      .to have_attributes(symbol: "NVDA", price: 140.81, change_percent: 4.357819, volume: 196_558_036, at: Time.utc(2026, 12, 23, 20, 24, 1))
    expect(movers).to have_attributes(trading: true, fetched_at: Time.current)
  end

  it "asks for ten companies of each, and gives up quickly" do
    answer
    movers

    %w[day_gainers day_losers most_actives].each do |ranking|
      expect(http).to have_received(:get).with(described_class::RANKING_URL, params: { scrIds: ranking, count: 10 }, timeout: 5).once
    end
  end

  it "ranks them on the figures it shows", :aggregate_failures do
    rows = [["AAA", 5.0, 10], ["BBB", 7.0, 30], ["CCC", 6.0, 20]].map do |symbol, change, volume|
      row.merge(symbol: symbol, regularMarketChangePercent: change, regularMarketVolume: volume)
    end
    answer(day_gainers: rows, day_losers: rows.map { |given| given.merge(regularMarketChangePercent: -given[:regularMarketChangePercent]) },
           most_actives: rows.rotate)

    expect(symbols(:gainers)).to eq(%w[BBB CCC AAA])
    expect(symbols(:losers)).to eq(%w[BBB CCC AAA])
    expect(symbols(:most_traded)).to eq(%w[BBB CCC AAA])
  end

  it "leaves out a company without a name or a figure" do
    answer(day_gainers: [row, row.merge(symbol: "AAA", longName: "", shortName: nil), row.merge(symbol: "BBB", regularMarketPrice: nil)])

    expect(symbols(:gainers)).to eq(%w[NVDA])
  end

  it "knows a closed market, and never dates a price in the future", :aggregate_failures do
    answer(day_gainers: [row.merge(marketState: "POST", regularMarketTime: 10.minutes.from_now.to_i)])

    expect(movers.trading).to be(false)
    expect(movers.at).to eq(Time.current)
  end

  it "tells a refusal from an answer it can't read", :aggregate_failures do
    answer(status: 429)
    expect { movers }.to raise_error(PriceSources::LiveRequest::RateLimitedError)

    ["<html>", { finance: { result: nil } }.to_json].each do |body|
      allow(http).to receive(:get).and_return(PriceSources::ImpersonatedHttpService::Response.new(status: 200, body: body))
      expect { movers }.to raise_error(PriceSources::FetchError, /unreadable/)
    end
  end
end
