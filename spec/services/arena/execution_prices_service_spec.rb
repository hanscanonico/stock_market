# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExecutionPricesService do
  let(:asset_a) { create(:stock) }
  let(:asset_b) { create(:stock) }
  let(:today) { Date.current }

  before do
    create(:stock_value, asset: asset_a, date: today - 2, base_price: 10)
    create(:stock_value, asset: asset_a, date: today - 1, base_price: 20, volume: 2_000)
    create(:stock_value, asset: asset_a, date: today,     base_price: 30, volume: 3_000)
    create(:stock_value, asset: asset_b, date: today - 1, base_price: 50)
  end

  it "returns close, date, and prev_close for a two-row asset" do
    result = described_class.call(asset_ids: [asset_a.id], on: today)
    point = result[asset_a.id]

    expect(point.close).to eq(30)
    expect(point.date).to eq(today)
    expect(point.prev_close).to eq(20)
  end

  it "returns the newest two bars' volumes" do
    point = described_class.call(asset_ids: [asset_a.id], on: today)[asset_a.id]

    expect(point).to have_attributes(volume: 3_000, prev_volume: 2_000)
  end

  it "returns the newest bar and the two before it" do
    create(:stock_value, asset: asset_a, date: today - 3, base_price: 5)
    point = described_class.call(asset_ids: [asset_a.id, asset_b.id], on: today)[asset_a.id]

    expect(point).to have_attributes(close: 30, prev_close: 20, prev_date: today - 1, prev_prev_close: 10)
  end

  it "ignores rows after the given date" do
    result = described_class.call(asset_ids: [asset_a.id], on: today - 1)
    point = result[asset_a.id]

    expect(point.close).to eq(20)
    expect(point.date).to eq(today - 1)
    expect(point.prev_close).to eq(10)
  end

  it "returns a nil prev_close for a single-row asset" do
    result = described_class.call(asset_ids: [asset_b.id], on: today)
    point = result[asset_b.id]

    expect(point.close).to eq(50)
    expect(point.prev_close).to be_nil
  end

  context "with an empty asset_ids list" do
    it "returns an empty hash" do
      expect(described_class.call(asset_ids: [], on: today)).to eq({})
    end
  end
end
