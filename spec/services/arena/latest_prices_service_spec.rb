# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LatestPricesService do
  let(:asset_a) { create(:stock) }
  let(:asset_b) { create(:stock) }
  let(:today) { Date.current }

  before do
    create(:stock_value, asset: asset_a, date: today - 2, base_price: 10)
    create(:stock_value, asset: asset_a, date: today - 1, base_price: 20)
    create(:stock_value, asset: asset_a, date: today,     base_price: 30)
    create(:stock_value, asset: asset_b, date: today - 1, base_price: 50)
  end

  it "returns the most-recent close on or before the given date for each asset" do
    result = described_class.call(asset_ids: [asset_a.id, asset_b.id], on: today)
    expect(result[asset_a.id]).to eq(30)
    expect(result[asset_b.id]).to eq(50)
  end

  it "does not include prices after the given date" do
    result = described_class.call(asset_ids: [asset_a.id], on: today - 1)
    expect(result[asset_a.id]).to eq(20)
  end

  context "with an empty asset_ids list" do
    it "returns an empty hash" do
      expect(described_class.call(asset_ids: [], on: today)).to eq({})
    end
  end

  it "omits assets with no data on or before the date" do
    result = described_class.call(asset_ids: [asset_b.id], on: today - 2)
    expect(result).not_to have_key(asset_b.id)
  end
end
