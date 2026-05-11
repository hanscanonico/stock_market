# frozen_string_literal: true

RSpec.shared_examples "an asset subclass" do |factory_name, expected_category|
  subject { build(factory_name) }

  describe ".category_name" do
    it "returns the correct category string" do
      expect(described_class.category_name).to eq(expected_category)
    end
  end

  describe "#category" do
    let(:asset) { build(factory_name) }

    it "returns the category string" do
      expect(asset.category).to eq(expected_category)
    end
  end

  describe "Asset scopes (filtered by type)" do
    describe ".recently_synced" do
      let!(:old)    { create(factory_name, last_synced_at: 2.days.ago) }
      let!(:recent) { create(factory_name, last_synced_at: 1.hour.ago) }

      it "orders by last_synced_at descending" do
        result = Asset.by_type(expected_category).recently_synced.where.not(last_synced_at: nil)
        expect(result.first).to eq(recent)
        expect(result.second).to eq(old)
      end
    end

    describe ".search" do
      let!(:asset) { create(factory_name, symbol: "FIND", name: "Findable Asset") }
      let!(:other) { create(factory_name, symbol: "OTHER", name: "Other Asset") }

      it "matches by symbol (case insensitive)" do
        expect(Asset.search("find")).to include(asset)
        expect(Asset.search("FIND")).to include(asset)
        expect(Asset.search("find")).not_to include(other)
      end

      it "matches by name (case insensitive)" do
        expect(Asset.search("findable")).to include(asset)
        expect(Asset.search("FINDABLE")).to include(asset)
      end

      it "returns partial matches" do
        expect(Asset.search("fin")).to include(asset)
      end

      context "when no match" do
        it "returns empty" do
          expect(Asset.search("zzznomatch")).to be_empty
        end
      end
    end
  end

  describe "#latest_asset_value" do
    let(:asset) { create(factory_name) }

    context "when asset has no values" do
      it "returns nil" do
        expect(asset.latest_asset_value).to be_nil
      end
    end

    context "when asset has values" do
      let!(:old_value) { create(:stock_value, asset: asset, date: 1.week.ago) }
      let!(:new_value) { create(:stock_value, asset: asset, date: 1.day.ago) }

      it "returns the most recent value" do
        expect(asset.latest_asset_value).to eq(new_value)
      end
    end
  end

  describe "#processed_name" do
    context "when custom_name is set" do
      let(:asset) { build(factory_name, name: "Real Name", custom_name: "Custom") }

      it "returns custom_name" do
        expect(asset.processed_name).to eq("Custom")
      end
    end

    context "when custom_name is nil" do
      let(:asset) { build(factory_name, name: "Real Name", custom_name: nil) }

      it "returns name" do
        expect(asset.processed_name).to eq("Real Name")
      end
    end

    context "when custom_name is an empty string" do
      let(:asset) { build(factory_name, name: "Real Name", custom_name: "") }

      it "returns name" do
        expect(asset.processed_name).to eq("Real Name")
      end
    end
  end

  describe "#to_param" do
    let(:asset) { build(factory_name, symbol: "SYM") }

    it "returns the symbol" do
      expect(asset.to_param).to eq("SYM")
    end
  end
end
