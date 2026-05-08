# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Stock, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:asset_values).dependent(:destroy) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:symbol) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:symbol) }
  end

  describe "scopes" do
    describe ".recently_synced" do
      let!(:old_stock) { create(:stock, last_synced_at: 2.days.ago) }
      let!(:recent_stock) { create(:stock, last_synced_at: 1.hour.ago) }
      let!(:never_synced_stock) { create(:stock, last_synced_at: nil) }

      it "orders stocks by last_synced_at descending (most recent first)" do
        synced_stocks = Assets::Stock.recently_synced.where.not(last_synced_at: nil)
        expect(synced_stocks.first).to eq(recent_stock)
        expect(synced_stocks.second).to eq(old_stock)
      end

      it "includes stocks that have been synced" do
        expect(Assets::Stock.recently_synced).to include(recent_stock, old_stock)
      end
    end

    describe ".search" do
      let!(:apple_stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
      let!(:microsoft_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

      it "searches by symbol (case insensitive)" do
        expect(Assets::Stock.search("aapl")).to include(apple_stock)
        expect(Assets::Stock.search("AAPL")).to include(apple_stock)
        expect(Assets::Stock.search("aapl")).not_to include(microsoft_stock)
      end

      it "searches by name (case insensitive)" do
        expect(Assets::Stock.search("apple")).to include(apple_stock)
        expect(Assets::Stock.search("APPLE")).to include(apple_stock)
        expect(Assets::Stock.search("microsoft")).to include(microsoft_stock)
      end

      it "returns partial matches" do
        expect(Assets::Stock.search("app")).to include(apple_stock)
        expect(Assets::Stock.search("micro")).to include(microsoft_stock)
      end

      context "when no match" do
        it "returns empty" do
          expect(Assets::Stock.search("xyz123")).to be_empty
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
end
