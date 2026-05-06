# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::AssetsIndexBuilderService do
  describe "#call" do
    let!(:stock_in_db) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

    context "without category filter" do
      it "returns all defined symbols" do
        builder = described_class.new.call

        expect(builder.symbols).to be_an(Array)
        expect(builder.symbols.first).to include(:symbol, :name, :category, :synced)
      end

      it "loads available categories" do
        builder = described_class.new.call

        expect(builder.categories).to be_an(Array)
        expect(builder.categories).not_to be_empty
      end

      it "sets default selected category to all" do
        builder = described_class.new.call

        expect(builder.selected_category).to eq("all")
      end

      it "sets sync_category to nil" do
        builder = described_class.new.call

        expect(builder.sync_category).to be_nil
      end

      it "marks synced stocks correctly" do
        builder = described_class.new.call

        aapl_data = builder.symbols.find { |s| s[:symbol] == "AAPL" }
        expect(aapl_data[:synced]).to be true
        expect(aapl_data[:asset_id]).to eq(stock_in_db.id)
      end
    end

    context "with category filter" do
      it "filters symbols by category" do
        builder = described_class.new(category_filter: "stock").call

        expect(builder.symbols).to all(include(category: "stock"))
        expect(builder.selected_category).to eq("stock")
      end

      it "sets sync_category to the valid category" do
        builder = described_class.new(category_filter: "stock").call

        expect(builder.sync_category).to eq("stock")
      end

      it "sets sync_category to nil for unknown category" do
        builder = described_class.new(category_filter: "malicious").call

        expect(builder.sync_category).to be_nil
      end

      context "when category filter is 'all'" do
        it "sets sync_category to nil" do
          builder = described_class.new(category_filter: "all").call

          expect(builder.sync_category).to be_nil
        end
      end

      it "returns empty list for non-matching category" do
        builder = described_class.new(category_filter: "nonexistent").call

        expect(builder.symbols).to be_empty
      end

      it "ignores 'all' as category filter" do
        all_builder = described_class.new(category_filter: "all").call
        no_filter_builder = described_class.new.call

        expect(all_builder.symbols.count).to eq(no_filter_builder.symbols.count)
      end
    end

    context "with search query" do
      it "filters symbols matching the symbol (case-insensitive)" do
        builder = described_class.new(search_query: "aapl").call
        expect(builder.symbols.pluck(:symbol)).to include("AAPL")
      end

      it "filters symbols matching the name (case-insensitive)" do
        builder = described_class.new(search_query: "apple").call
        expect(builder.symbols.pluck(:symbol)).to include("AAPL")
      end

      context "when no symbol or name matches" do
        it "returns an empty list" do
          builder = described_class.new(search_query: "ZZZNOMATCH").call
          expect(builder.symbols).to be_empty
        end
      end

      it "exposes search_query on the result" do
        builder = described_class.new(search_query: "aapl").call
        expect(builder.search_query).to eq("aapl")
      end

      it "works combined with category filter" do
        builder = described_class.new(search_query: "aapl", category_filter: "stock").call
        expect(builder.symbols).to all(include(category: "stock"))
        expect(builder.symbols.pluck(:symbol)).to include("AAPL")
      end
    end
  end
end
