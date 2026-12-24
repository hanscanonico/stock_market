# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::PriceList do
  include_context "with live quotes"

  def known_symbols(assets) = described_class.new(assets).known_prices.map { |live| live.asset.symbol }

  let(:quoted) { create(:stock, symbol: "AAPL", current_price: 100, current_price_date: Date.yesterday) }

  before { publish(live_quote("AAPL")) }

  it "leaves out a row whose price is on its way" do
    expect(known_symbols([quoted, create(:stock, symbol: "MSFT")])).to eq(["AAPL"])
  end

  it "doesn't wait for a symbol that is no longer quoted", :aggregate_failures do
    gone = create(:stock, symbol: "HOLX", current_price: 76.01, current_price_date: "2026-04-07")

    expect(known_symbols([quoted, gone])).to eq(%w[AAPL HOLX])
    expect(described_class.new([quoted, gone]).stale_symbols).to be_empty
  end
end
