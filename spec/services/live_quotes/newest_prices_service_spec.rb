# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::NewestPricesService do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  # A Wednesday at noon in New York.
  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  def shares(*symbols) = symbols.map { |symbol| create(:stock, symbol: symbol, currency: "USD") }

  it "gives each asset its newest price", :aggregate_failures do
    apple, coke = shares("AAPL", "KO")
    allow(PriceSources::YahooQuotesService).to receive(:call).and_return([live_quote("AAPL", price: 101.0)])
    prices = described_class.call([apple, coke])

    expect(prices[apple.id].price).to eq(101.0)
    expect(prices[coke.id]).to be_without_quote
  end

  context "with more assets than a run asks for" do
    before { stub_const("#{described_class}::MOST", 1) }

    it "asks first for the one longest without a price" do
      asked = []
      allow(PriceSources::YahooQuotesService).to receive(:call) do |symbols:, **|
        asked.concat(symbols)
        symbols.map { |symbol| live_quote(symbol, price: 101.0) }
      end
      assets = shares("AAA", "BBB")
      3.times { described_class.call(assets) && travel(5.minutes) }

      expect(asked).to eq(%w[AAA BBB AAA])
    end

    it "doesn't spend its turn on a symbol the source doesn't know" do
      allow(PriceSources::YahooQuotesService).to receive(:call).and_return([])
      assets = shares("GONE", "GOOD")
      2.times { described_class.call(assets) }

      expect(PriceSources::YahooQuotesService).to have_received(:call).with(symbols: ["GOOD"], day: false)
    end
  end
end
