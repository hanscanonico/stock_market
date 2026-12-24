# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooWeekPricesService do
  let(:http) { instance_double(PriceSources::ImpersonatedHttpService) }

  def answer(body, status: 200)
    allow(http).to receive(:get)
      .and_return(PriceSources::ImpersonatedHttpService::Response.new(status: status, body: body.to_json))
  end

  def prices(meta, *closes)
    { spark: { result: [{ symbol: "VOD.L", response: [{ meta: meta, timestamp: [100, 1000, 1900].first(closes.size),
                                                        indicators: { quote: [{ close: closes }] } }] }] } }
  end

  def week(symbol = "VOD.L") = described_class.call(symbol: symbol, http: http)

  it "asks for a price every 15 minutes over five days" do
    answer(prices({ currency: "USD" }, 10.0))
    week("AAPL")

    expect(http).to have_received(:get)
      .with(PriceSources::YahooQuotesService::SPARK_URL, params: { symbols: "AAPL", range: "5d", interval: "15m" }, timeout: 5).once
  end

  it "reads the prices in major units, and leaves out a time without one" do
    answer(prices({ currency: "GBp" }, 7210.0, nil, 7250.0))

    expect(week).to have_attributes(symbol: "VOD.L", points: [[100, 72.1], [1900, 72.5]])
  end

  it "has no price for a symbol the source doesn't know" do
    answer({ spark: { result: nil, error: { code: "Not Found" } } }, status: 404)

    expect(week).to have_attributes(symbol: "VOD.L", points: [])
  end
end
