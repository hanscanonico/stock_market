# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::SearchTexts do
  def texts(asset, first_year: 1980) = described_class.new(asset, first_year: first_year)
  def french(asset) = I18n.with_locale(:fr) { texts(asset).title }

  {
    stock: ["Apple Inc. (AAPL) Stock Price Today and Chart", "Action Apple Inc. (AAPL) : cours du jour"],
    etf: ["AAPL Price Today and Chart: Apple Inc.", "ETF AAPL : cours du jour, Apple Inc."],
    index: ["Apple Inc. (AAPL) Today: Level, Chart and Returns", "Apple Inc. (AAPL) : cours du jour et graphique"],
    crypto: ["Apple Inc. (AAPL) Price Today and Chart", "Apple Inc. (AAPL) : cours du jour et graphique"],
    commodity: ["Apple Inc. Price Today and Chart (AAPL)", "Apple Inc. (AAPL) : cours du jour et graphique"],
    interest_rate: ["Apple Inc. Yield Today (AAPL) and Chart", "Apple Inc. (AAPL) : niveau du jour"]
  }.each do |category, (title, french_title)|
    it "asks for the search of its category, #{category}, in both languages", :aggregate_failures do
      asset = create(category, symbol: "AAPL", name: "Apple Inc.", currency: "USD")

      expect(texts(asset).title).to eq(title)
      expect(french(asset).tr("\u00a0\u202f", " ")).to eq(french_title)
      expect(texts(asset).description).to include("Apple Inc.").or include("AAPL")
      expect(texts(asset).description).to include("since 1980")
    end
  end

  it "writes a pair of currencies as people do", :aggregate_failures do
    pair = create(:foreign_exchange, symbol: "EURUSD=X", name: "Euro / US Dollar")

    expect(texts(pair).title).to start_with("EUR/USD Exchange Rate Today and Chart")
    expect(texts(pair).description).to start_with("EUR/USD exchange rate today")
  end

  it "adds no article to a name that has its own" do
    stock = create(:stock, symbol: "BA", name: "The Boeing Company", currency: "USD")

    expect(texts(stock).description).to start_with("The Boeing Company stock price today, with its change")
  end

  it "promises no price of today for a stock that has left the market", :aggregate_failures do
    asset = create(:stock, symbol: "HOLX", name: "Hologic", currency: "USD")
    allow(asset).to receive(:retired?).and_return(true)

    expect(texts(asset).title).to eq("Hologic (HOLX): Price History and Chart")
    expect(texts(asset).description).to include("no longer trades").and include("since 1980")
  end

  it "promises nothing without prices", :aggregate_failures do
    asset = create(:stock, symbol: "NEW", name: "Newcomer", currency: "USD")

    expect(texts(asset, first_year: nil).title).to eq("Newcomer (NEW)")
    expect(texts(asset, first_year: nil).description).to eq("Newcomer (NEW): prices are on their way.")
  end
end
