# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::SearchSuggestionsService do
  before do
    { "NVDA" => "NVIDIA Corporation", "AAPL" => "Apple Inc.", "KO" => "The Coca-Cola Company", "DELL" => "Dell Technologies Inc.",
      "META" => "Meta Platforms Inc.", "JNJ" => "Johnson & Johnson" }.each { |symbol, name| create(:stock, symbol: symbol, name: name) }
    create(:etf, symbol: "SPY", name: "SPDR S&P 500 ETF Trust")
    create(:index, symbol: "^GSPC", name: "S&P 500")
  end

  def symbols(query) = described_class.call(query: query).map(&:symbol)

  it "forgives a slip or two, swapped letters and missing spaces", :aggregate_failures do
    { "nvidea" => %w[NVDA], "appel" => %w[AAPL], "cocacola" => %w[KO], "facebok" => %w[META], "nvda corp" => %w[NVDA],
      "johnson and johnson" => %w[JNJ] }.each { |query, expected| expect(symbols(query)).to eq(expected) }
  end

  it "puts the plainest name first" do
    expect(symbols("s&p500")).to eq(%w[^GSPC SPY])
  end

  it "finds a name whose words come in another order or with others between" do
    create(:foreign_exchange, symbol: "EURUSD=X", name: "Euro vs US Dollar")

    expect(["euro/dollar", "dollar euro", "eur/usd"].map { |query| symbols(query) }).to all(eq(%w[EURUSD=X]))
  end

  it "knows an asset by its symbol next to words of its name, as assistants type them", :aggregate_failures do
    create(:etf, symbol: "TLT", name: "iShares 20+ Year Treasury Bond ETF")
    create(:etf, symbol: "VXUS", name: "Vanguard Total International Stock Index Fund ETF")
    create(:stock, symbol: "MC.PA", name: "LVMH Moët Hennessy Louis Vuitton")

    { "TLT long treasury bond ETF" => %w[TLT], "Vanguard Total International Stock Market ETF (VXUS)" => %w[VXUS],
      "coca cola ko" => %w[KO], "MC.PA moet" => %w[MC.PA], "nvda and jnj, nvidia and johnson" => %w[JNJ NVDA] }
      .each { |query, expected| expect(symbols(query)).to match_array(expected) }
  end

  it "knows a symbol in capitals next to anything else, once nothing is closer", :aggregate_failures do
    create(:index, symbol: "^VIX", name: "CBOE Volatility Index")

    expect(["NVDA earnings", "S&P, NVDA. And KO?", "fear index ^VIX"].map { |query| symbols(query) }).to eq([%w[NVDA], %w[NVDA], %w[^VIX]])
    expect(symbols("NVDA AAPL KO DELL")).to eq(%w[NVDA AAPL DELL])
  end

  it "doesn't take a word for a symbol", :aggregate_failures do
    create(:stock, symbol: "ALL", name: "The Allstate Corporation")
    create(:stock, symbol: "DOW", name: "Dow Inc.")

    expect(["all world etf", "dow transport fund", "All World ETF"].map { |query| symbols(query) }).to all(be_empty)
  end

  it "leaves out the words for a price or a share", :aggregate_failures do
    expect(["apple stock", "price of apple", "action apple", "cours de bourse d'apple"].map { |query| symbols(query) }).to all(eq(%w[AAPL]))
  end

  it "shows what the same search finds in every category, however short" do
    expect(%w[nvi KO].map { |query| symbols(query) }).to eq([%w[NVDA], %w[KO]])
  end

  it "stops at three" do
    %w[A B C D].each { |letter| create(:stock, symbol: "ZEN#{letter}", name: "Zenith #{letter}") }

    expect(symbols("zenyth").size).to eq(3)
  end

  it "has nothing for a word like no other, too short or too long, or for no search at all" do
    expect(["hello", "nvx", "the company inc", "%%%%", "nvidea " * 10, "", nil].map { |query| symbols(query) }).to all(be_empty)
  end
end
