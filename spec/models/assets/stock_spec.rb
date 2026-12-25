# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Stock do
  describe "associations" do
    it "has one asset as assetable" do
      stock = create(:assets_stock)
      asset = create(:asset, assetable: stock)
      expect(stock.asset).to eq(asset)
    end
  end

  # Many got there by rising, which a test over past years couldn't know: see docs/adr/0022-funds-traded-by-name.md.
  it "keeps stocks added for being popular today out of the agents' own picks", :aggregate_failures do
    expect(Asset.symbols_traded_by_name_only).to include("ANT", "SPCX", "ASML", "RKLB")
    expect(Asset.symbols_traded_by_name_only).not_to include("AAPL", "BRK-B")
  end

  describe "via the Asset model" do
    describe "scopes" do
      describe ".search" do
        let!(:apple_stock)     { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
        let!(:microsoft_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

        it "searches by symbol (case insensitive)" do
          expect(Asset.search("aapl")).to include(apple_stock)
          expect(Asset.search("aapl")).not_to include(microsoft_stock)
        end

        it "searches by name (case insensitive)" do
          expect(Asset.search("apple")).to include(apple_stock)
          expect(Asset.search("microsoft")).to include(microsoft_stock)
        end

        it "finds a share class written with a dot or a dash", :aggregate_failures do
          berkshire = create(:stock, symbol: "BRK-B", name: "Berkshire Hathaway Inc. Class B")
          lvmh = create(:stock, symbol: "MC.PA", name: "LVMH")

          expect(%w[BRK.B brk-b].map { |query| Asset.search(query) }).to all(contain_exactly(berkshire))
          expect(%w[MC.PA mc-pa].map { |query| Asset.search(query) }).to all(contain_exactly(lvmh))
        end

        it "finds a company by the longer names it goes by" do
          lvmh = create(:stock, symbol: "MC.PA", name: SymbolsNames::StockNames::NAMES.dig("MC.PA", :name))

          expect(["LVMH", "Louis Vuitton", "moet"].map { |query| Asset.search(query) }).to all(contain_exactly(lvmh))
        end

        it "ignores accents and apostrophes on either side", :aggregate_failures do
          loreal = create(:stock, symbol: "OR.PA", name: "L'Oréal")
          mcdonalds = create(:stock, symbol: "MCD", name: "McDonald's Corporation")

          expect(["loreal", "l'oreal", "L’ORÉAL"].map { |query| Asset.search(query) }).to all(contain_exactly(loreal))
          expect(["mcdonalds", "mcdonald's", "mcdonáld"].map { |query| Asset.search(query) }).to all(contain_exactly(mcdonalds))
        end

        it "ignores spaces around the text or doubled inside it", :aggregate_failures do
          coca_cola = create(:stock, symbol: "KO", name: "The Coca-Cola Company")
          tko = create(:stock, symbol: "TKO", name: "TKO Group Holdings")
          alphabet = create(:stock, symbol: "GOOGL", name: "Alphabet Inc. Class A")

          expect(["ko ", " KO"].map { |query| Asset.search(query) }).to all(contain_exactly(coca_cola, tko))
          expect(["microsoft  corp", "microsoft\u00a0"].map { |query| Asset.search(query) }).to all(contain_exactly(microsoft_stock))
          expect(Asset.search("google ")).to contain_exactly(alphabet)
        end

        it "finds a company by the name people call it", :aggregate_failures do
          alphabet = create(:stock, symbol: "GOOGL", name: "Alphabet Inc. Class A")
          meta = create(:stock, symbol: "META", name: "Meta Platforms Inc.")

          expect(["google", "Goo"].map { |query| Asset.search(query) }).to all(contain_exactly(alphabet))
          expect(Asset.search("facebook")).to contain_exactly(meta)
        end

        it "returns partial matches" do
          expect(Asset.search("app")).to include(apple_stock)
          expect(Asset.search("micro")).to include(microsoft_stock)
        end

        context "when no match" do
          it "returns empty" do
            expect(Asset.search("xyz123")).to be_empty
          end
        end
      end
    end

    describe "#latest_asset_value" do
      let(:stock) { create(:stock) }

      context "when stock has no values" do
        it "returns nil" do
          expect(stock.latest_asset_value).to be_nil
        end
      end

      context "when stock has values" do
        let!(:old_value) { create(:stock_value, asset: stock, date: 1.week.ago) }
        let!(:new_value) { create(:stock_value, asset: stock, date: 1.day.ago) }

        it "returns the most recent stock value" do
          expect(stock.latest_asset_value).to eq(new_value)
        end
      end
    end

    describe "#processed_name" do
      context "when custom_name is set" do
        let(:stock) { create(:stock, name: "Apple Inc.", custom_name: "Apple") }

        it "returns custom_name" do
          expect(stock.processed_name).to eq("Apple")
        end
      end

      context "when custom_name is nil" do
        let(:stock) { create(:stock, name: "Apple Inc.", custom_name: nil) }

        it "returns name" do
          expect(stock.processed_name).to eq("Apple Inc.")
        end
      end

      context "when custom_name is blank" do
        let(:stock) { create(:stock, name: "Apple Inc.", custom_name: "") }

        it "returns name" do
          expect(stock.processed_name).to eq("Apple Inc.")
        end
      end
    end

    describe "validations" do
      it { expect(build(:stock)).to validate_presence_of(:symbol) }
      it { expect(build(:stock)).to validate_presence_of(:name) }
      it { expect(build(:stock)).to validate_uniqueness_of(:symbol) }
    end
  end
end
