# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::RolloutService do
  subject(:source) { described_class.new(ruby: ruby, python: python) }

  let(:ruby) { PriceSources::InMemory.new(name: "ruby") }
  let(:python) { PriceSources::InMemory.new(name: "python") }
  let(:rows) { [price_row(Date.new(2026, 11, 6))] }

  before do
    [ruby, python].each { |fake| %w[AAPL MSFT].each { |symbol| fake.add_rows(symbol, rows) } }
    Flipper.enable_actor(:yahoo_ruby_client, Flipper::Actor.new("AAPL"))
  end

  it "fetches a symbol the feature covers from the Ruby client" do
    expect(source.fetch(symbol: "AAPL", since: nil)).to eq(rows)
    expect([ruby.requests, python.requests]).to eq([[{ symbol: "AAPL", since: nil }], []])
  end

  it "fetches any other symbol from yfinance" do
    source.fetch(symbol: "MSFT", since: Date.new(2026, 11, 1))

    expect([ruby.requests, python.requests]).to eq([[], [{ symbol: "MSFT", since: Date.new(2026, 11, 1) }]])
  end

  it "names the source that serves each symbol" do
    expect(%w[AAPL MSFT].map { |symbol| source.name_for(symbol) }).to eq(%w[ruby python])
  end

  context "with the feature off" do
    before { Flipper.disable(:yahoo_ruby_client) }

    it "fetches every symbol from yfinance" do
      expect(%w[AAPL MSFT].map { |symbol| source.name_for(symbol) }).to eq(%w[python python])
    end
  end

  context "with the feature on for a percentage of symbols" do
    before do
      Flipper.disable(:yahoo_ruby_client)
      Flipper.enable_percentage_of_actors(:yahoo_ruby_client, 20)
    end

    it "sends about that share of the configured symbols to the Ruby client" do
      symbols = Asset.all_defined_symbols.pluck(:symbol)

      expect(symbols.count { |symbol| source.name_for(symbol) == "ruby" }.fdiv(symbols.size)).to be_within(0.03).of(0.2)
    end
  end
end
