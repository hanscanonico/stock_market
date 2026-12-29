# frozen_string_literal: true

require "rails_helper"

RSpec.describe SymbolsNames do
  let(:dummy_class) do
    Class.new do
      include SymbolsNames
      extend SymbolsNames::ClassMethods
    end
  end

  describe ".category_for_symbol" do
    context "with known symbols" do
      it "returns 'stock' for known stock symbols" do
        expect(dummy_class.category_for_symbol("AAPL")).to eq("stock")
        expect(dummy_class.category_for_symbol("MSFT")).to eq("stock")
        expect(dummy_class.category_for_symbol("TSLA")).to eq("stock")
      end

      it "returns 'index' for known index symbols" do
        expect(dummy_class.category_for_symbol("^GSPC")).to eq("index")
        expect(dummy_class.category_for_symbol("^DJI")).to eq("index")
        expect(dummy_class.category_for_symbol("^IXIC")).to eq("index")
      end

      it "returns 'crypto' for known crypto symbols" do
        expect(dummy_class.category_for_symbol("BTC-USD")).to eq("crypto")
        expect(dummy_class.category_for_symbol("ETH-USD")).to eq("crypto")
      end

      it "returns 'foreign_exchange' for known forex symbols" do
        expect(dummy_class.category_for_symbol("EURUSD=X")).to eq("foreign_exchange")
        expect(dummy_class.category_for_symbol("GBPUSD=X")).to eq("foreign_exchange")
      end

      it "returns 'commodity' for known commodity symbols" do
        expect(dummy_class.category_for_symbol("GC=F")).to eq("commodity")
        expect(dummy_class.category_for_symbol("CL=F")).to eq("commodity")
      end

      it "returns 'interest_rate' for known interest rate symbols" do
        expect(dummy_class.category_for_symbol("^TNX")).to eq("interest_rate")
        expect(dummy_class.category_for_symbol("^IRX")).to eq("interest_rate")
        expect(dummy_class.category_for_symbol("^TYX")).to eq("interest_rate")
      end

      it "returns 'etf' for known ETF symbols" do
        expect(dummy_class.category_for_symbol("SPY")).to eq("etf")
        expect(dummy_class.category_for_symbol("QQQ")).to eq("etf")
        expect(dummy_class.category_for_symbol("IWDA.AS")).to eq("etf")
      end
    end

    context "with pattern-based detection" do
      it "detects index symbols starting with ^" do
        expect(dummy_class.category_for_symbol("^UNKNOWN")).to eq("index")
        expect(dummy_class.category_for_symbol("^CUSTOM")).to eq("index")
      end

      it "detects foreign exchange symbols with pattern" do
        expect(dummy_class.category_for_symbol("AUD/CAD")).to eq("foreign_exchange")
      end

      it "detects crypto symbols with pattern" do
        expect(dummy_class.category_for_symbol("DOGE/USD")).to eq("crypto")
        expect(dummy_class.category_for_symbol("ADA/USD")).to eq("crypto")
      end

      it "detects commodity symbols with pattern" do
        expect(dummy_class.category_for_symbol("XPT")).to eq("commodity")
      end
    end

    context "with unknown symbols" do
      it "defaults to 'stock'" do
        expect(dummy_class.category_for_symbol("UNKNOWN")).to eq("stock")
        expect(dummy_class.category_for_symbol("ABC123")).to eq("stock")
      end
    end
  end

  describe ".currency_for_symbol" do
    it "returns USD currency for a known stock" do
      expect(dummy_class.currency_for_symbol("AAPL")).to eq({ currency: "USD" })
    end

    it "returns EUR currency for a Paris-listed stock" do
      expect(dummy_class.currency_for_symbol("ACA.PA")).to eq({ currency: "EUR" })
    end

    it "returns base and quote currencies for a forex pair" do
      expect(dummy_class.currency_for_symbol("EURUSD=X")).to eq({
        base_currency: "EUR", quote_currency: "USD"
      })
    end

    it "returns USD currency for a known crypto" do
      expect(dummy_class.currency_for_symbol("BTC-USD")).to eq({ currency: "USD" })
    end

    it "returns USD for an unknown symbol" do
      expect(dummy_class.currency_for_symbol("UNKNOWN_XYZ")).to eq({ currency: "USD" })
    end
  end

  describe ".all_symbols_by_category" do
    it "returns a hash with all categories" do
      result = dummy_class.all_symbols_by_category

      expect(result).to be_a(Hash)
      expect(result.keys).to contain_exactly(
        :stock, :index, :foreign_exchange, :crypto, :commodity, :interest_rate, :etf
      )
    end

    it "returns arrays of symbols for each category" do
      result = dummy_class.all_symbols_by_category

      expect(result[:stock]).to be_an(Array)
      expect(result[:stock]).to include("AAPL", "MSFT", "TSLA")

      expect(result[:index]).to be_an(Array)
      expect(result[:index]).to include("^GSPC", "^DJI")

      expect(result[:crypto]).to be_an(Array)
      expect(result[:crypto]).to include("BTC-USD", "ETH-USD")
    end
  end

  describe "USD conversion coverage" do
    let(:asset_currencies) do
      Asset::NAMES_MODULES.values.flat_map { |mod| mod::NAMES.values.filter_map { |data| data[:currency] } }.uniq
    end
    let(:currencies_with_usd_pair) do
      SymbolsNames::ForeignExchangeNames::NAMES.values.filter_map do |pair|
        currencies = pair.values_at(:base_currency, :quote_currency)
        (currencies - ["USD"]).first if currencies.include?("USD")
      end
    end

    # Currencies::ConverterService.rate_on only reads direct pairs; Arena skips any asset it cannot price in USD.
    it "declares a direct USD pair for every asset currency" do
      expect(asset_currencies - ["USD"] - currencies_with_usd_pair).to be_empty
    end
  end

  describe "constants" do
    it "defines StockNames::NAMES" do
      expect(SymbolsNames::StockNames::NAMES).to be_a(Hash)
      expect(SymbolsNames::StockNames::NAMES["AAPL"]).to eq({ name: "Apple Inc.", in_text: "Apple", currency: "USD" })
    end

    it "defines IndexNames::NAMES" do
      expect(SymbolsNames::IndexNames::NAMES).to be_a(Hash)
      expect(SymbolsNames::IndexNames::NAMES["^GSPC"]).to eq({
        name: "S&P 500", in_text: "the S&P 500", in_text_fr: "le S&P 500", aka: "SP500", currency: "USD"
      })
    end

    it "defines CryptoNames::NAMES" do
      expect(SymbolsNames::CryptoNames::NAMES).to be_a(Hash)
      expect(SymbolsNames::CryptoNames::NAMES["BTC-USD"]).to eq({ name: "Bitcoin", in_text: "Bitcoin", in_text_fr: "le bitcoin", currency: "USD" })
    end

    it "defines ForeignExchangeNames::NAMES" do
      expect(SymbolsNames::ForeignExchangeNames::NAMES).to be_a(Hash)
      expect(SymbolsNames::ForeignExchangeNames::NAMES["EURUSD=X"]).to eq({
        name: "Euro vs US Dollar", name_fr: "Euro / dollar américain", base_currency: "EUR", quote_currency: "USD"
      })
    end

    it "defines CommodityNames::NAMES" do
      expect(SymbolsNames::CommodityNames::NAMES).to be_a(Hash)
      expect(SymbolsNames::CommodityNames::NAMES["GC=F"]).to eq({
        name: "Gold", name_fr: "Or", in_text: "gold", in_text_fr: "l'or", currency: "USD", unit: "troy_ounce"
      })
    end

    it "says what the price of each commodity is for, in both languages", :aggregate_failures do
      units = SymbolsNames::CommodityNames::NAMES.group_by { |_, attributes| attributes[:unit] }.transform_values { it.map(&:first) }

      expect(units).to match("troy_ounce" => match_array(%w[GC=F SI=F PL=F PA=F]), "barrel" => %w[CL=F], "gallon" => %w[RB=F],
                             "million_btu" => %w[NG=F], "metric_ton" => %w[CC=F], "soybean_bushel" => %w[ZS=F],
                             "pound" => match_array(%w[HG=F KC=F SB=F CT=F LE=F GF=F HE=F]))
      I18n.available_locales.each do |locale|
        expect(I18n.t("live_quotes.price_per", locale: locale).keys.map(&:to_s)).to match_array(units.keys), locale.to_s
      end
    end

    it "defines InterestRateNames::NAMES" do
      expect(SymbolsNames::InterestRateNames::NAMES).to be_a(Hash)
      expect(SymbolsNames::InterestRateNames::NAMES["^TNX"]).to eq({ name: "US 10 Year Treasury", name_fr: "Taux américain à 10 ans", currency: "USD" })
    end

    it "defines EtfNames::NAMES" do
      expect(SymbolsNames::EtfNames::NAMES).to be_a(Hash)
      expect(SymbolsNames::EtfNames::NAMES["SPY"]).to eq({
        name: "State Street SPDR S&P 500 ETF Trust", in_text: "the S&P 500 (SPY)", in_text_fr: "le S&P 500 (SPY)", currency: "USD"
      })
    end

    it "has what a sentence calls every index and commodity, in both languages" do
      names = SymbolsNames::IndexNames::NAMES.merge(SymbolsNames::CommodityNames::NAMES)

      expect(names.reject { |_symbol, attrs| attrs[:in_text] && attrs[:in_text_fr] }).to be_empty
    end
  end

  it "knows one way for a symbol to trade in the Arena besides the usual one" do
    values = Asset::NAMES_MODULES.values.flat_map { |names| names::NAMES.values.pluck(:arena) }.compact

    expect(values - ["by_name"]).to be_empty
  end

  describe "stock names" do
    it "writes US share classes with a dash, as the price source does", :aggregate_failures do
      us_symbols = SymbolsNames::StockNames::NAMES.select { |_symbol, attrs| attrs[:currency] == "USD" }.keys

      expect(us_symbols).to include("BRK-B", "BF-B")
      expect(us_symbols.grep(/\./)).to be_empty
    end

    it "knows companies by the name people use" do
      brands = SymbolsNames::StockNames::NAMES.values_at("SPCX", "SNAP", "GSK").pluck(:aka)

      expect(brands).to eq(%w[SpaceX Snapchat GlaxoSmithKline])
    end

    it "knows the full name of the companies it calls by a shorter one" do
      full_names = SymbolsNames::StockNames::NAMES.values_at("MC.PA", "SGO.PA", "RMS.PA", "VIE.PA").pluck(:aka)

      expect(full_names).to eq(["LVMH Moët Hennessy Louis Vuitton", "Compagnie de Saint-Gobain", "Hermès International",
                                "Veolia Environnement"])
    end

    it "calls no company by the ticker of another one" do
      names = SymbolsNames::StockNames::NAMES.transform_values { |attrs| attrs[:name].upcase }

      expect(names.select { |symbol, name| names.key?(name) && symbol != name }).to be_empty
    end

    it "names each share class", :aggregate_failures do
      names = SymbolsNames::StockNames::NAMES.transform_values { |attrs| attrs[:name] }

      expect(names["FOX"]).to eq("Fox Corporation Class B")
      expect(names.values.tally.select { |_name, count| count > 1 }).to be_empty
    end

    it "keeps the apostrophe in possessive company names" do
      names = SymbolsNames::StockNames::NAMES.transform_values { |attrs| attrs[:name] }

      expect(names.slice("DPZ", "LOW", "MCD", "MCO", "OR.PA", "ORLY")).to eq(
        "DPZ" => "Domino's Pizza Inc.",
        "LOW" => "Lowe's Companies Inc.",
        "MCD" => "McDonald's Corporation",
        "MCO" => "Moody's Corporation",
        "OR.PA" => "L'Oréal",
        "ORLY" => "O'Reilly Automotive Inc."
      )
    end

    it "has no US name cut down to a single word outside the known one-word companies" do
      single_word_names = %w[ConocoPhillips KeyCorp TransUnion]
      cut = SymbolsNames::StockNames::NAMES.filter_map do |symbol, attrs|
        symbol if Asset.us_ticker?(symbol) && attrs[:name].exclude?(" ") && single_word_names.exclude?(attrs[:name])
      end

      expect(cut).to be_empty
    end

    it "names the European companies as people do, without their legal form" do
      european = SymbolsNames::StockNames::NAMES.reject { |symbol, _attrs| Asset.us_ticker?(symbol) }

      expect(european.values.pluck(:name).grep(/ (S\.?A\.?|S\.?E\.?|N\.?V\.?|AG|plc)\z/i)).to be_empty
    end
  end
end
