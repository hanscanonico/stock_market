# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::QuickSearch do
  include ActiveSupport::Testing::TimeHelpers

  let(:session) { Date.new(2026, 12, 23) }

  before { travel_to(Time.utc(2026, 12, 24, 9)) }

  def list(type, symbol, name, close: 100, volume: 1_000, on: session)
    create(type, symbol: symbol, name: name).tap { |asset| seed_asset_values(asset, [on]) { { close: close, volume: volume } } }
  end

  def symbols(query, **) = described_class.new(query, **).assets.map(&:symbol)

  def answer(query) = described_class.new(query).answer&.symbol

  describe "#assets" do
    it "puts a whole name or symbol first, then what starts with the text, then the rest", :aggregate_failures do
      list(:stock, "NG", "NovaGold Resources Inc.", volume: 90_000)
      list(:etf, "GLD", "SPDR Gold Shares", volume: 80_000)
      list(:stock, "GS", "Goldman Sachs Group Inc.", volume: 70_000)
      list(:commodity, "GC=F", "Gold", volume: 1)

      expect(symbols("gold")).to eq(%w[GC=F GS GLD NG])
      expect(symbols("gs")).to eq(%w[GS])
    end

    it "keeps to the assets it is given, for a slip of the finger too" do
      list(:stock, "KO", "The Coca-Cola Company")
      list(:stock, "CCEP", "Coca-Cola Europacific Partners PLC")
      tested = Asset.where(symbol: "KO")

      expect([symbols("coca"), symbols("coca", among: tested), symbols("coca-coal", among: tested)]).to match([contain_exactly("KO", "CCEP"), ["KO"], ["KO"]])
    end

    it "knows the English name of what has a French one" do
      list(:stock, "GS", "Goldman Sachs Group Inc.", volume: 70_000)
      list(:commodity, "GC=F", "Gold", volume: 1)

      expect(I18n.with_locale(:fr) { [symbols("gold"), symbols("or").first] }).to eq([%w[GC=F GS], "GC=F"])
    end

    it "knows a share class by either spelling, and a company by the name everybody uses" do
      list(:stock, "BRK-B", "Berkshire Hathaway Inc. Class B")
      list(:stock, "META", "Meta Platforms Inc.")

      expect(%w[brk.b BRK-B facebook].map { answer(it) }).to eq(%w[BRK-B BRK-B META])
    end

    it "knows a company by the name a broker gives it, legal form included", :aggregate_failures do
      list(:stock, "ORA.PA", "Orange")
      list(:stock, "OBT", "Orange County Bancorp Inc.", volume: 90_000)
      list(:stock, "TSM", "Taiwan Semiconductor Manufacturing Company Ltd.")
      list(:index, "^TWII", "Taiwan Weighted Index")

      expect(["Orange SA", "orange s.a.", "ORANGE SE", "Orange N.V."].map { answer(it) }).to all(eq("ORA.PA"))
      expect([answer("taiwan se"), answer("orange co")]).to eq(%w[TSM OBT])
    end

    it "knows two currencies by the way they are quoted" do
      list(:foreign_exchange, "EURUSD=X", "Euro vs US Dollar")
      list(:foreign_exchange, "EURCAD=X", "Euro vs Canadian Dollar")

      expect(%w[EUR/USD eurusd].map { answer(it) }).to eq(%w[EURUSD=X EURUSD=X])
    end

    it "orders names as close as each other by the money traded" do
      list(:stock, "AWK", "American Water Works Company Inc.", close: 130, volume: 1_000)
      list(:stock, "AXP", "American Express Company", close: 380, volume: 900)
      list(:stock, "AIG", "American International Group Inc.", close: 80, volume: 1_100)

      expect(symbols("american")).to eq(%w[AXP AWK AIG])
    end

    it "doesn't multiply an index by its level, nor a crypto by its price" do
      list(:stock, "BAC", "Bank of America Corporation", close: 60, volume: 1_000)
      list(:index, "^BVSP", "Bovespa Index", close: 160_000, volume: 50_000)
      list(:crypto, "BCH-USD", "Bitcoin Cash", close: 600, volume: 40_000)

      expect(symbols("b")).to eq(%w[BAC ^BVSP BCH-USD])
    end

    it "puts what stopped trading last" do
      list(:stock, "FRCB", "First Republic Bank", volume: 90_000, on: Date.new(2023, 5, 1))
      list(:index, "^BKX", "KBW Bank Index", volume: 0)

      expect(symbols("bank")).to eq(%w[^BKX FRCB])
    end

    it "takes a symbol as people type it", :aggregate_failures do
      list(:index, "^VIX", "CBOE Volatility Index")
      list(:stock, "BRK-B", "Berkshire Hathaway Inc. Class B")

      expect([answer("vix"), answer("^VIX"), answer("brk.b"), answer(" BRK-B ")]).to eq(%w[^VIX ^VIX BRK-B BRK-B])
    end

    it "knows what people call the S&P 500 and Alphabet", :aggregate_failures do
      list(:etf, "SPY", "SPDR S&P 500 ETF Trust", volume: 90_000)
      list(:index, "^GSPC", "S&P 500")
      list(:stock, "GOOGL", "Alphabet Inc. Class A")

      expect([symbols("sp500").first, symbols("s&p 500").first, symbols("google").first]).to eq(%w[^GSPC ^GSPC GOOGL])
    end

    it "reads the names of the page's language" do
      list(:commodity, "SI=F", "Silver")

      expect(I18n.with_locale(:fr) { symbols("argent") }).to eq(%w[SI=F])
    end

    it "stops at six and says how many there are", :aggregate_failures do
      8.times { |i| list(:stock, "ZEN#{i}", "Zenith #{i}") }
      search = described_class.new("zenith")

      expect(search.assets.size).to eq(6)
      expect(search).to be_more
      expect(search.count).to eq(8)
    end

    it "keeps an asset that has no price yet, after the others" do
      create(:stock, symbol: "NEWA", name: "Newell One")
      list(:stock, "NEWB", "Newell Two")

      expect(symbols("newell")).to eq(%w[NEWB NEWA])
    end

    it "guesses once nothing matches", :aggregate_failures do
      list(:stock, "NVDA", "NVIDIA Corporation")

      expect(symbols("nvidea")).to eq(%w[NVDA])
      expect(described_class.new("nvidea")).to be_guessed
      expect(described_class.new("nvidia")).not_to be_guessed
      expect(described_class.new("nvidea").count).to eq(0)
    end

    it "has nothing for no text at all, nor for an apostrophe alone" do
      list(:stock, "NVDA", "NVIDIA Corporation")

      expect([nil, "", "  ", "'"].map { |query| symbols(query) }).to all(be_empty)
    end
  end

  describe "#answer" do
    before do
      list(:stock, "F", "Ford Motor Company")
      list(:stock, "HIG", "The Hartford Financial Services Group Inc.", volume: 9_000)
      list(:stock, "BAC", "Bank of America Corporation")
      list(:stock, "BNY", "Bank of New York Mellon Corporation")
    end

    it "is the whole symbol, or the one name closer than the others", :aggregate_failures do
      expect(answer("f")).to eq("F")
      expect(answer("ford")).to eq("F")
      expect(answer("hartford")).to eq("HIG")
    end

    it "leaves the choice between names as close as each other", :aggregate_failures do
      expect(answer("bank")).to be_nil
      expect(answer("nothing like it")).to be_nil
      expect(answer("")).to be_nil
    end
  end
end
