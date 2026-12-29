# frozen_string_literal: true

require "rails_helper"

RSpec.describe Asset do
  describe ".model_class_for_category" do
    it "maps known categories to the correct class" do
      expect(described_class.model_class_for_category("stock")).to eq(Assets::Stock)
      expect(described_class.model_class_for_category("crypto")).to eq(Assets::Crypto)
      expect(described_class.model_class_for_category("index")).to eq(Assets::Index)
      expect(described_class.model_class_for_category("foreign_exchange")).to eq(Assets::ForeignExchange)
      expect(described_class.model_class_for_category("commodity")).to eq(Assets::Commodity)
      expect(described_class.model_class_for_category("interest_rate")).to eq(Assets::InterestRate)
      expect(described_class.model_class_for_category("etf")).to eq(Assets::Etf)
    end

    it "returns nil for unknown category" do
      expect(described_class.model_class_for_category("unknown")).to be_nil
    end
  end

  describe "CATEGORIES" do
    it "names every asset type" do
      expect(described_class::CATEGORIES.map { |category| described_class.model_class_for_category(category).name })
        .to match_array(described_class.assetable_types)
    end

    it "gives every category at least one symbol of its own, so no category tab is empty" do
      owned = described_class.all_defined_symbols.map { |entry| described_class.category_for_symbol(entry[:symbol]) }.uniq

      expect(owned).to match_array(Asset::CATEGORIES)
    end
  end

  describe ".in_category" do
    let!(:stock) { create(:stock, symbol: "AAPL") }
    let!(:crypto) { create(:crypto, symbol: "BTC") }

    it "filters to the given category" do
      expect(described_class.in_category("crypto")).to contain_exactly(crypto)
    end

    context "with a nil category" do
      it "returns every asset" do
        expect(described_class.in_category(nil)).to contain_exactly(stock, crypto)
      end
    end

    context "with the \"all\" sentinel" do
      it "returns every asset" do
        expect(described_class.in_category("all")).to contain_exactly(stock, crypto)
      end
    end
  end

  describe ".excluding_symbol" do
    let!(:stock) { create(:stock, symbol: "AAPL") }
    let!(:crypto) { create(:crypto, symbol: "BTC") }

    it "excludes the given symbol" do
      expect(described_class.excluding_symbol("AAPL")).to contain_exactly(crypto)
    end

    context "with a nil symbol" do
      it "returns every asset" do
        expect(described_class.excluding_symbol(nil)).to contain_exactly(stock, crypto)
      end
    end
  end

  describe ".find_by_symbol" do
    let!(:stock) { create(:stock, symbol: "AAPL") }
    let!(:crypto) { create(:crypto, symbol: "BTC") }

    it "finds a stock by symbol" do
      expect(described_class.find_by_symbol("AAPL")).to eq(stock)
    end

    it "finds a crypto by symbol" do
      expect(described_class.find_by_symbol("BTC")).to eq(crypto)
    end

    context "when symbol does not exist" do
      it "returns nil" do
        expect(described_class.find_by_symbol("NOTEXIST")).to be_nil
      end
    end
  end

  describe ".spelled_otherwise" do
    it "finds nothing for a symbol written as we hold it, or the page would redirect to itself" do
      create(:stock, symbol: "AAPL")

      expect(described_class.spelled_otherwise("AAPL")).to be_nil
    end
  end

  describe ".find_by_symbol!" do
    let!(:stock) { create(:stock, symbol: "TSLA") }

    context "when found" do
      it "returns the asset" do
        expect(described_class.find_by_symbol!("TSLA")).to eq(stock)
      end
    end

    context "when not found" do
      it "raises ActiveRecord::RecordNotFound" do
        expect { described_class.find_by_symbol!("NOTEXIST") }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe "#refresh_price_cache!" do
    let(:stock) { create(:stock) }

    context "when asset has no values" do
      it "sets current_price to nil" do
        stock.refresh_price_cache!
        expect(stock.reload.current_price).to be_nil
      end

      it "sets current_price_date to nil" do
        stock.refresh_price_cache!
        expect(stock.reload.current_price_date).to be_nil
      end

      it "sets daily_change_percent to nil" do
        stock.refresh_price_cache!
        expect(stock.reload.daily_change_percent).to be_nil
      end
    end

    context "when asset has values" do
      let!(:older_value) { create(:stock_value, asset: stock, date: 2.days.ago, open: 90.0, close: 95.0) }
      let!(:latest_value) { create(:stock_value, asset: stock, date: 1.day.ago, open: 100.0, close: 110.0) }

      before { stock.refresh_price_cache! }

      it "sets current_price to the latest close" do
        expect(stock.reload.current_price).to eq(latest_value.close)
      end

      it "sets current_price_date to the latest date" do
        expect(stock.reload.current_price_date).to eq(latest_value.date)
      end

      it "sets daily_change_percent to the change since the previous close" do
        expect(stock.reload.daily_change_percent).to eq(15.79)
      end
    end
  end

  describe "#category" do
    it "returns the category derived from assetable_type" do
      {
        "Assets::Stock" => "stock", "Assets::Crypto" => "crypto",
        "Assets::Index" => "index", "Assets::ForeignExchange" => "foreign_exchange",
        "Assets::Commodity" => "commodity", "Assets::InterestRate" => "interest_rate",
        "Assets::Etf" => "etf"
      }.each do |type, expected|
        asset = build(:asset, assetable_type: type)
        expect(asset.category).to eq(expected)
      end
    end
  end

  describe "#common_name" do
    {
      [:stock, "NVDA", "NVIDIA Corporation"] => "NVDA", [:stock, "BRK-B", "Berkshire Hathaway"] => "BRK-B",
      [:etf, "VWCE.DE", "Vanguard FTSE All-World"] => "VWCE.DE", [:stock, "MC.PA", "LVMH"] => "LVMH",
      [:crypto, "BTC-USD", "Bitcoin"] => "Bitcoin", [:index, "^GSPC", "S&P 500"] => "S&P 500"
    }.each do |(type, symbol, name), common_name|
      it "calls #{symbol} #{common_name}, and keeps the other name for a second line", :aggregate_failures do
        asset = build(type, symbol: symbol, name: name)

        expect(asset.common_name).to eq(common_name)
        expect([asset.common_name, asset.other_name]).to contain_exactly(symbol, asset.processed_name)
      end
    end
  end

  describe "#name_in_text" do
    it "has the article that a sentence needs, and is the common name of an asset without a name of its own here", :aggregate_failures do
      fund = build(:etf, symbol: "IWDA.AS", name: "iShares Core MSCI World UCITS ETF")

      expect(build(:stock, symbol: "AAPL", name: "Apple Inc.").name_in_text).to eq("Apple")
      expect(fund.name_in_text).to eq("the MSCI World (IWDA.AS)")
      expect(I18n.with_locale(:fr) { fund.name_in_text }).to eq("le MSCI World (IWDA.AS)")
      expect([build(:index, symbol: "^FCHI"), build(:commodity, symbol: "CL=F")].map(&:name_in_text)).to eq(["the CAC 40", "crude oil (WTI)"])
      expect(build(:etf, symbol: "VWCE.DE", name: "Vanguard FTSE All-World").name_in_text).to eq("VWCE.DE")
      expect(build(:stock, symbol: "MC.PA", name: "LVMH").name_in_text).to eq("LVMH")
    end
  end

  describe ".named" do
    def names(symbol) = described_class.named(symbol).then { |asset| [asset.common_name, asset.name_in_text] }

    it "names the asset of a symbol from the lists alone, as the stored one would be", :aggregate_failures do
      expect(%w[GC=F MC.PA ETH-USD KO SPY].map { |symbol| names(symbol) })
        .to eq([%w[Gold gold], %w[LVMH LVMH], %w[Ethereum Ethereum], %w[KO KO], ["SPY", "the S&P 500 (SPY)"]])
      expect(I18n.with_locale(:fr) { names("GC=F") }).to eq(["Or", "l'or"])
      expect(described_class.named("^GSPC")).to be_new_record.and have_attributes(category: "index")
    end

    it "keeps the symbol of an asset that left the lists" do
      expect(%w[GONE GONE.PA].map { |symbol| names(symbol) }).to eq([%w[GONE GONE], %w[GONE.PA GONE.PA]])
    end
  end

  describe "#currency_or_usd" do
    it "returns the asset's own currency" do
      expect(build(:asset, currency: "EUR").currency_or_usd).to eq("EUR")
    end

    it "falls back to USD for a blank currency" do
      expect(build(:asset, currency: nil).currency_or_usd).to eq("USD")
      expect(build(:asset, currency: "").currency_or_usd).to eq("USD")
    end
  end

  describe "#dividends_in_returns" do
    it "goes by the kind of asset, and by the entry of an index that counts them", :aggregate_failures do
      expect([build(:stock), build(:etf), build(:crypto)].map(&:dividends_in_returns)).to eq([:reinvested, :reinvested, nil])
      expect(%w[^GSPC ^SP500TR ^XAX].map { build(:index, symbol: it).dividends_in_returns }).to eq(%i[left_out reinvested unknown])
    end
  end

  describe "#cache_fingerprint" do
    let(:asset) { create(:asset) }

    it "returns nil for an asset that has never been synced" do
      asset.update!(last_synced_at: nil)
      expect(asset.cache_fingerprint).to be_nil
    end

    it "embeds the id and sync time so it changes after a re-sync" do
      asset.update!(last_synced_at: Time.zone.at(1_000))
      before = asset.cache_fingerprint
      asset.update!(last_synced_at: Time.zone.at(2_000))

      expect(before).to eq("#{asset.id}-1000")
      expect(asset.cache_fingerprint).to eq("#{asset.id}-2000")
    end
  end
end
