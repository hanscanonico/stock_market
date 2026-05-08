# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::All, type: :model do
  describe "#to_asset" do
    it "resolves to the concrete asset for a valid type" do
      stock = create(:stock)
      all_asset = described_class.find_by(symbol: stock.symbol)
      expect(all_asset.to_asset).to eq(stock)
    end

    it "raises ArgumentError for an invalid asset_type" do
      all_asset = described_class.new(asset_type: "Kernel", id: 1)
      expect { all_asset.to_asset }.to raise_error(ArgumentError, /Invalid asset type: Kernel/)
    end
  end
end
