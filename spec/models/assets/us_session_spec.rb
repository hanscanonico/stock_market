# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::UsSession do
  let(:session_date) { Date.new(2026, 12, 18) }

  def priced(symbol, on: session_date, price: 50, **)
    create(:stock, symbol: symbol, current_price: price, current_price_date: on, **)
  end

  it "is the date most US stocks share" do
    priced("AHEAD", on: session_date + 1)
    priced("AAPL")
    priced("KO")

    expect(described_class.new).to have_attributes(date: session_date, stocks: match_array(Asset.where(symbol: %w[AAPL KO])))
  end

  it "keeps to dollar stocks worth a dollar or more" do
    priced("AAPL")
    priced("PENNY", price: 0.99)
    priced("MC.PA", currency: "EUR")
    create(:crypto, symbol: "BTC-USD", current_price: 50, current_price_date: session_date)

    expect(described_class.new.stocks.map(&:symbol)).to eq(%w[AAPL])
  end

  it "has no date before the first prices" do
    create(:stock, current_price_date: nil)

    expect(described_class.new).to have_attributes(date: nil, stocks: be_empty)
  end
end
