# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assetable do
  describe "delegation to the shared asset record" do
    let(:asset) { create(:stock, symbol: "DELG", name: "Delegation Co", currency: "EUR") }
    let(:assetable) { asset.assetable }

    it "delegates shared column readers to the asset" do
      expect(assetable.symbol).to eq("DELG")
      expect(assetable.name).to eq("Delegation Co")
      expect(assetable.currency).to eq("EUR")
      expect(assetable.category).to eq("stock")
      expect(assetable.to_param).to eq(asset.to_param)
      expect(assetable.processed_name).to eq(asset.processed_name)
    end
  end

  describe ".category_name" do
    it "is implemented by each concrete assetable type" do
      Asset.asset_classes.each do |klass|
        expect(klass.category_name).to be_present
      end
    end

    it "raises NotImplementedError for a type that does not implement it" do
      dummy = Class.new do
        def self.name = "Dummy"
        extend Assetable::ClassMethods
      end

      expect { dummy.category_name }.to raise_error(NotImplementedError, /Dummy/)
    end
  end
end
